import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'tab_visibility.dart';

class UavFlightForecastTab extends StatefulWidget {
  const UavFlightForecastTab({super.key});
  @override State<UavFlightForecastTab> createState()=>_UavFlightForecastTabState();
}
class _UavFlightForecastTabState extends State<UavFlightForecastTab>
    with AutomaticKeepAliveClientMixin, TabVisibilityStateMixin {
  static const _pressures=[1000,975,950,925,900,875,850,825,800,775,750,725,700,675,650,625,600,575,550,525,500,475,450,425,400,375,350,325,300,275,250,225,200,175,150,125,100,70,50,40,30,20,15,10];
  static final Map<String,_Forecast> _cache={};
  static final Map<String,double> _elevationCache={};
  final _place=TextEditingController(),_lat=TextEditingController(),_lon=TextEditingController(),_min=TextEditingController(text:'400'),_max=TextEditingController(text:'1000'),_limit=TextEditingController(text:'20');
  List<_Place> _places=[];_Forecast? _forecast;bool _loading=false,_searching=false,_fixed=false;int _count=10,_spacing=100,_selectedHour=0;String? _error;
  @override bool get wantKeepAlive=>true;
  @override void dispose(){_place.dispose();_lat.dispose();_lon.dispose();_min.dispose();_max.dispose();_limit.dispose();super.dispose();}
  double _height(int p)=>((1-math.pow(p/1013.25,1/5.25588))/2.25577e-5).toDouble();
  List<int>? _levels(double lo,double hi,double elev){
    final all=_pressures.map((p)=>(p:p,h:_height(p))).toList()..sort((a,b)=>a.h.compareTo(b.h));
    final low=all.where((x)=>x.h<=elev+lo).lastOrNull,high=all.where((x)=>x.h>=elev+hi).firstOrNull;
    if(low==null||high==null)return null;
    final v=all.where((x)=>x.h>=low.h&&x.h<=high.h).map((x)=>x.p).toList();
    return v.length>=3&&v.length<=8?v:null;
  }
  List<double> _altitudes(double lo,double hi){
    if(!_fixed)return List.generate(_count,(i)=>lo+(hi-lo)*i/(_count-1));
    final n=((hi-lo)/_spacing).floor()+1;if(n<2||n>20)return [];
    final a=List.generate(n,(i)=>lo+i*_spacing);return a;
  }
  Future<void> _search() async {
    if(_place.text.trim().length<2){setState(()=>_error='Enter a place name to search.');return;}
    setState(()=>_searching=true);
    try{
      final u=Uri.https('geocoding-api.open-meteo.com','/v1/search',{'name':_place.text.trim(),'count':'6','language':'en','format':'json'});
      final res=await http.get(u).timeout(const Duration(seconds:15));
      if(res.statusCode!=200)throw Exception('Location search failed.');
      final raw=(jsonDecode(res.body) as Map)['results'];
      final list=raw is List?raw.whereType<Map<String,dynamic>>().map(_Place.fromJson).toList():< _Place>[];
      if(mounted)setState(()=>_places=list);
    }catch(e){if(mounted)setState(()=>_error=e.toString());}
    finally{if(mounted)setState(()=>_searching=false);}
  }
  Future<void> _current() async {
    setState(() { _loading = true; _error = null; });
    try{
      if(!await Geolocator.isLocationServiceEnabled())throw Exception('Location services are turned off.');
      var p=await Geolocator.checkPermission();if(p==LocationPermission.denied)p=await Geolocator.requestPermission();
      if(p==LocationPermission.denied||p==LocationPermission.deniedForever)throw Exception('Location permission was not granted.');
      final pos=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.low,timeLimit:Duration(seconds:15)));
      _lat.text=pos.latitude.toStringAsFixed(5);_lon.text=pos.longitude.toStringAsFixed(5);_place.text='Current location';await _load();
    }catch(e){if(mounted)setState(()=>_error=e.toString());}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _load({bool refresh=false}) async {
    final lat=double.tryParse(_lat.text),lon=double.tryParse(_lon.text),lo=double.tryParse(_min.text),hi=double.tryParse(_max.text);
    if(lat==null||lon==null||lat.abs()>90||lon.abs()>180){setState(()=>_error='Enter valid coordinates.');return;}
    if(lo==null||hi==null||lo<33||hi<=lo||hi>30000){setState(()=>_error='Altitude range must be 33–30,000 ft AGL.');return;}
    final feet=_altitudes(lo,hi);if(feet.length<2||feet.length>20){setState(()=>_error='Choose intervals that produce 2–20 readings.');return;}
    setState(() { _loading = true; _error = null; });
    try{
      // A small terrain lookup lets us request only pressure levels spanning
      // the selected band; one forecast response then serves every height.
      final locationKey='${lat.toStringAsFixed(3)}:${lon.toStringAsFixed(3)}';
      double? elevation=_elevationCache[locationKey];
      if(elevation==null){
        final er=await http.get(Uri.https('api.open-meteo.com','/v1/elevation',{'latitude':'$lat','longitude':'$lon'})).timeout(const Duration(seconds:15));
        if(er.statusCode!=200)throw Exception('Terrain elevation lookup failed.');
        final el=((jsonDecode(er.body) as Map)['elevation'] as List?)?.first;
        if(el is! num)throw Exception('Terrain elevation is unavailable.');
        elevation=el.toDouble();
        if(_elevationCache.length>=32)_elevationCache.remove(_elevationCache.keys.first);
        _elevationCache[locationKey]=elevation;
      }
      final elev=elevation,loM=lo/3.28084,hiM=hi/3.28084,levels=_levels(loM,hiM,elev);
      if(levels==null)throw Exception('The model cannot bracket this entire altitude range. Narrow the range and try again.');
      final key='${lat.toStringAsFixed(3)}:${lon.toStringAsFixed(3)}:${levels.join(",")}';
      final cached=_cache[key];if(!refresh&&cached!=null&&DateTime.now().difference(cached.saved)<const Duration(hours:3)){final reused=_forAltitudes(cached,feet);if(mounted)setState(()=>_forecast=reused);return;}
      final variables=['temperature_2m','wind_gusts_10m','wind_speed_10m','wind_direction_10m',...levels.expand((p)=>['wind_speed_${p}hPa','wind_direction_${p}hPa','geopotential_height_${p}hPa'])];
      final uri=Uri.https('api.open-meteo.com','/v1/gfs',{'latitude':'$lat','longitude':'$lon','hourly':variables.join(','),'forecast_days':'16','timezone':'auto','wind_speed_unit':'mph','temperature_unit':'fahrenheit','timeformat':'unixtime'});
      final res=await http.get(uri).timeout(const Duration(seconds:30));if(res.statusCode!=200)throw Exception('Forecast provider returned ${res.statusCode}.');
      final root=jsonDecode(res.body) as Map<String,dynamic>,h=root['hourly'] as Map<String,dynamic>?,times=h?['time'];
      if(h==null||times is! List||times.length<2)throw Exception('Forecast data is incomplete.');
      final offsetSeconds=(root['utc_offset_seconds'] as num?)?.toInt()??0;
      final columns=levels.map((p){final s=h['wind_speed_${p}hPa'],d=h['wind_direction_${p}hPa'],z=h['geopotential_height_${p}hPa'];if(s is! List||d is! List||z is! List||s.length!=times.length||d.length!=times.length||z.length!=times.length)throw Exception('Missing data at $p hPa.');return(s:s,d:d,z:z);}).toList();
      final dates=<DateTime>[],profiles=<List<_Sample>>[],readings=<List<_Reading>>[];
      for(var i=0;i<times.length;i++){
        final profile=<_Sample>[];
        final s10=(h['wind_speed_10m'] as List?)?[i],d10=(h['wind_direction_10m'] as List?)?[i];
        if(s10 is num&&d10 is num)profile.add(_Sample(10,s10.toDouble(),d10.toDouble()));
        for(final c in columns){final s=c.s[i],d=c.d[i],z=c.z[i];if(s is num&&z is num&&(s==0||d is num)){final agl=z.toDouble()-elev;if(agl>0)profile.add(_Sample(agl,s.toDouble(),s==0?null:(d as num).toDouble()));}}
        profile.sort((a,b)=>a.height.compareTo(b.height));profiles.add(profile);
        dates.add(DateTime.fromMillisecondsSinceEpoch((times[i] as num).toInt()*1000,isUtc:true));
        readings.add(feet.map((f){final v=_interpolate(profile,f/3.28084);return _Reading(f,v?.speed,v?.direction);}).toList());
      }
      final gust=h['wind_gusts_10m'] as List?,temp=h['temperature_2m'] as List?;
      final forecast=_Forecast(dates,profiles,readings,feet,gust?.map((v)=>(v as num?)?.toDouble()).toList()??List<double?>.filled(dates.length,null),temp?.map((v)=>(v as num?)?.toDouble()).toList()??List<double?>.filled(dates.length,null),DateTime.now(),elev,offsetSeconds);
      if(_cache.length>=8){final oldest=_cache.entries.reduce((a,b)=>a.value.saved.isBefore(b.value.saved)?a:b).key;_cache.remove(oldest);}_cache[key]=forecast;if(mounted)setState(()=>_forecast=forecast);
    }catch(e){if(mounted)setState(()=>_error=e.toString().replaceFirst('Exception: ',''));}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  _Sample? _interpolate(List<_Sample> p,double target){
    if(p.isEmpty){return null;}
    final exact=p.where((s)=>(s.height-target).abs()<1).firstOrNull;
    if(exact!=null){return exact;}
    _Sample? a,b;for(final s in p){if(s.height<target){a=s;}else if(s.height>target){b=s;break;}}
    if(a==null||b==null)return null;final gap=b.height-a.height;if(gap<=0||gap>500)return null;final f=(target-a.height)/gap;
    (double,double) uv(_Sample s){if(s.speed==0||s.direction==null)return(0,0);final r=s.direction!*math.pi/180;return(-s.speed*math.sin(r),-s.speed*math.cos(r));}
    final x=uv(a),y=uv(b),u=x.$1+(y.$1-x.$1)*f,v=x.$2+(y.$2-x.$2)*f,spd=math.sqrt(u*u+v*v);
    return _Sample(target,spd,spd<1e-8?null:(math.atan2(-u,-v)*180/math.pi+360)%360);
  }
  _Forecast _forAltitudes(_Forecast source,List<double> feet){
    final rows=source.profiles.map((profile)=>feet.map((f){final value=_interpolate(profile,f/3.28084);return _Reading(f,value?.speed,value?.direction);}).toList()).toList();
    return _Forecast(source.times,source.profiles,rows,feet,source.gusts,source.temps,source.saved,source.elevation,source.utcOffsetSeconds);
  }
  String _formatTime(DateTime utc,int offset)=>utc.add(Duration(seconds:offset)).toUtc().toString().replaceFirst('Z','');
  String _dir(double? d){if(d==null)return'Calm';const n=['N','NE','E','SE','S','SW','W','NW'];return'${n[(d/45).round()%8]} · ${d.round()}°';}
  String _outlook(_Forecast f,double limit){
    final speeds=<double?>[];
    for(final row in f.readings){
      if(row.any((r)=>r.speed==null)){speeds.add(null);}
      else{speeds.add(row.map((r)=>r.speed!).reduce((a,b)=>a>b?a:b));}
    }
    final windows=<List<DateTime>>[];
    for(var i=0;i<speeds.length-1;i++){
      final a=speeds[i],b=speeds[i+1],t0=f.times[i],t1=f.times[i+1];
      final gap=t1.difference(t0).inMinutes;
      if(a==null||b==null||gap<=0||gap>210){continue;}
      final aSafe=a<limit,bSafe=b<limit;
      if(!aSafe&&!bSafe){continue;}
      final cross=aSafe&&bSafe?t1:t0.add(Duration(milliseconds:(t1.difference(t0).inMilliseconds*((limit-a)/(b-a))).round()));
      final start=aSafe?t0:cross,end=bSafe?t1:cross;
      if(!end.isAfter(start)){continue;}
      if(windows.isNotEmpty&&windows.last[1]==start){windows.last[1]=end;}
      else{windows.add([start,end]);}
    }
    if(windows.isEmpty){return 'No continuous below-limit period with complete altitude coverage was found.';}
    final now=DateTime.now().toUtc();
    final current=windows.where((w)=>!w[0].isAfter(now)&&w[1].isAfter(now)).firstOrNull;
    final next=windows.where((w)=>w[0].isAfter(now)).firstOrNull;
    final longest=windows.reduce((a,b)=>a[1].difference(a[0])>=b[1].difference(b[0])?a:b);
    String span(List<DateTime> w)=>'${_formatTime(w[0],f.utcOffsetSeconds)} – ${_formatTime(w[1],f.utcOffsetSeconds)}';
    final lines=<String>[];
    if(current!=null){
      lines.add('Currently below your limit until ${_formatTime(current[1],f.utcOffsetSeconds)}.');
    }else if(next!=null){
      lines.add('Next below-limit period: ${span(next)}.');
    }
    lines.add('Longest period below your limit across the full altitude band: ${(longest[1].difference(longest[0]).inMinutes/60).toStringAsFixed(1)} hours · ${span(longest)}.');
    return lines.join('\n');
  }
  String _dayKey(DateTime utc,int offset) {
    final d=utc.add(Duration(seconds:offset));
    return '${d.year}-${d.month}-${d.day}';
  }
  String _dayLabel(DateTime utc,int offset) {
    final d=utc.add(Duration(seconds:offset));
    final now=DateTime.now().toUtc().add(Duration(seconds:offset));
    final today=DateTime.utc(now.year,now.month,now.day);
    final date=DateTime.utc(d.year,d.month,d.day);
    final diff=date.difference(today).inDays;
    if(diff==0)return 'Today';
    if(diff==1)return 'Tomorrow';
    const weekdays=['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
    const months=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${weekdays[d.weekday - 1]} ${months[d.month - 1]} ${d.day}';
  }
  String _hourLabel(DateTime utc,int offset) {
    final d=utc.add(Duration(seconds:offset));
    final h=d.hour;
    return '${h % 12 == 0 ? 12 : h % 12}:${d.minute.toString().padLeft(2, '0')}${h < 12 ? ' AM' : ' PM'}';
  }
  String _dateLabel(DateTime utc,int offset) {
    final d=utc.add(Duration(seconds:offset));
    const months=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${months[d.month-1]} ${d.day}, ${d.year}';
  }
  Color _windColor(double? speed,double limit) {
    if(speed==null)return Colors.grey;
    if(speed<limit*0.7)return Colors.green;
    if(speed<limit)return Colors.orange;
    return Colors.red;
  }
  String _windRank(double? speed,double limit) {
    if(speed==null)return 'Unavailable';
    if(speed<limit*0.7)return 'Good';
    if(speed<limit)return 'Caution';
    return 'Above limit';
  }
  Widget _hourDetails(BuildContext context, _Forecast f, int i, double limit) {
    final theme = Theme.of(context);
    final rows = f.readings[i];
    final available = rows.where((r) => r.speed != null).length;
    final surface = f.profiles[i].isNotEmpty
        ? '${f.profiles[i].first.speed.toStringAsFixed(1)} mph'
        : '—';
    final gust = f.gusts[i] == null ? '—' : '${f.gusts[i]!.round()} mph';
    final temp = f.temps[i] == null ? '—' : '${f.temps[i]!.round()} °F';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              Text('Surface wind: $surface'),
              Text('Surface gust: $gust'),
              Text('Temperature: $temp'),
              Text('$available of ${rows.length} heights available'),
            ],
          ),
          const SizedBox(height: 8),
          Table(
            columnWidths: const {
              0: FlexColumnWidth(1.1),
              1: FlexColumnWidth(1.2),
              2: FlexColumnWidth(1),
            },
            children: [
              TableRow(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                ),
                children: [
                  for (final label in ['Altitude', 'Wind speed', 'Direction'])
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 6,
                      ),
                      child: Text(label, style: theme.textTheme.labelMedium),
                    ),
                ],
              ),
              ...rows.map(
                (r) => TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 6,
                      ),
                      child: Text('${r.altitude.round()} ft'),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 6,
                      ),
                      child: Text(
                        r.speed == null
                            ? 'Unavailable'
                            : '${r.speed!.toStringAsFixed(1)} mph',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _windColor(r.speed, limit),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 6,
                      ),
                      child: Text(r.speed == null ? '—' : _dir(r.direction)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            rows.any((r) => r.speed == null)
                ? 'Some heights have no usable model data.'
                : (rows.any((r) => r.speed! >= limit)
                    ? 'At least one altitude reaches or exceeds your wind limit.'
                    : 'All selected altitudes are below your wind limit.'),
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  @override Widget build(BuildContext context){
    super.build(context);
    final f=_forecast,limit=double.tryParse(_limit.text)??20,theme=Theme.of(context);
    final hour=f==null?0:_selectedHour.clamp(0,f.times.length-1).toInt();
    final dayStarts=<int>[];
    if(f!=null){
      for(var i=0;i<f.times.length;i++){
        if(i==0||_dayKey(f.times[i],f.utcOffsetSeconds)!=_dayKey(f.times[i-1],f.utcOffsetSeconds)){
          dayStarts.add(i);
        }
      }
    }
    final readings=f==null?< _Reading>[]:f.readings[hour];
    final available=readings.where((r)=>r.speed!=null).toList();
    final peak=available.isEmpty?null:available.map((r)=>r.speed!).reduce((a,b)=>a>b?a:b);
    return SingleChildScrollView(padding:const EdgeInsets.all(12),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:980),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text('UAV flight forecast',style:theme.textTheme.titleLarge),const Text('Wind by altitude · NOAA GFS · up to 16 days'),const SizedBox(height:10),
        Row(children:[Expanded(child:TextField(controller:_place,decoration:const InputDecoration(labelText:'Search a city or place',prefixIcon:Icon(Icons.search)),onSubmitted:(_)=>_search())),const SizedBox(width:8),FilledButton.tonal(onPressed:_searching?null:_search,child:_searching?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Text('Search'))]),
        ..._places.map((p)=>ListTile(dense:true,title:Text(p.label),leading:const Icon(Icons.place),onTap:(){_place.text=p.label;_lat.text=p.lat.toStringAsFixed(5);_lon.text=p.lon.toStringAsFixed(5);setState(()=>_places=[]);_load();})),
        Wrap(spacing:8,runSpacing:8,children:[SizedBox(width:140,child:TextField(controller:_lat,decoration:const InputDecoration(labelText:'Latitude'))),SizedBox(width:140,child:TextField(controller:_lon,decoration:const InputDecoration(labelText:'Longitude'))),OutlinedButton.icon(onPressed:_loading?null:_current,icon:const Icon(Icons.my_location),label:const Text('Use current location')),FilledButton.icon(onPressed:_loading?null:()=>_load(refresh:true),icon:const Icon(Icons.refresh),label:const Text('Get forecast'))]),
      ]))),
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text('Altitude range · feet AGL',style:theme.textTheme.titleMedium),Wrap(spacing:8,children:[SizedBox(width:130,child:TextField(controller:_min,decoration:const InputDecoration(labelText:'Minimum'))),SizedBox(width:130,child:TextField(controller:_max,decoration:const InputDecoration(labelText:'Maximum')))]),
        const SizedBox(height:8),SegmentedButton<bool>(segments:const[ButtonSegment(value:false,label:Text('Number of readings')),ButtonSegment(value:true,label:Text('Fixed spacing'))],selected:{_fixed},onSelectionChanged:(v)=>setState(()=>_fixed=v.first)),
        if(!_fixed)Wrap(spacing:8,children:[5,10,20].map((v)=>ChoiceChip(label:Text('$v readings'),selected:_count==v,onSelected:(_)=>setState(()=>_count=v))).toList())
        else ...[Wrap(spacing:8,children:[50,100,250].map((v)=>ChoiceChip(label:Text('Every $v ft'),selected:_spacing==v,onSelected:(_)=>setState(()=>_spacing=v))).toList()),const Text('The final reading may fall short of the maximum altitude.',style:TextStyle(fontSize:12))],
        SizedBox(width:180,child:TextField(controller:_limit,decoration:const InputDecoration(labelText:'Preferred wind limit · mph'),onChanged:(_)=>setState((){}))),
        Align(alignment:Alignment.centerRight,child:OutlinedButton(onPressed:_loading?null:()=>_load(),child:const Text('Apply range'))),
      ]))),
      if(_error!=null)Card(color:theme.colorScheme.errorContainer,child:Padding(padding:const EdgeInsets.all(12),child:Text(_error!,style:TextStyle(color:theme.colorScheme.onErrorContainer)))),
      if(f!=null)...[
        Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text('Forecast timeline',style:theme.textTheme.titleMedium),
          const SizedBox(height:4),
          Text('${_dayLabel(f.times[hour],f.utcOffsetSeconds)} · ${_dateLabel(f.times[hour],f.utcOffsetSeconds)} · ${_hourLabel(f.times[hour],f.utcOffsetSeconds)} local time',style:theme.textTheme.titleSmall),
          const SizedBox(height:4),
          Slider(
            value:hour.toDouble(),min:0,max:(f.times.length-1).toDouble(),
            divisions:f.times.length-1,
            label:'${_dateLabel(f.times[hour],f.utcOffsetSeconds)} ${_hourLabel(f.times[hour],f.utcOffsetSeconds)}',
            onChanged:(v)=>setState(()=>_selectedHour=v.round()),
          ),
          SizedBox(height:42,child:ListView.separated(
            scrollDirection:Axis.horizontal,itemCount:dayStarts.length,
            separatorBuilder:(_,_)=>const SizedBox(width:6),
            itemBuilder:(context,index){
              final i=dayStarts[index];
              final selected=_dayKey(f.times[hour],f.utcOffsetSeconds)==_dayKey(f.times[i],f.utcOffsetSeconds);
              return ChoiceChip(
                label:Text(_dayLabel(f.times[i],f.utcOffsetSeconds)),
                selected:selected,
                onSelected:(_)=>setState(()=>_selectedHour=i),
              );
            },
          )),
          const SizedBox(height:8),
          Wrap(spacing:12,runSpacing:6,children:[
            _windLegend(Colors.green,'Good'),
            _windLegend(Colors.orange,'Caution'),
            _windLegend(Colors.red,'Above limit'),
          ]),
          const Divider(height:20),
          Row(children:[
            Expanded(child:Text('Wind outlook at selected hour',style:theme.textTheme.titleSmall)),
            Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(color:_windColor(peak,limit).withValues(alpha:0.14),borderRadius:BorderRadius.circular(16)),child:Text(_windRank(peak,limit),style:TextStyle(color:_windColor(peak,limit),fontWeight:FontWeight.w600))),
          ]),
          const SizedBox(height:4),
          Text('Maximum wind across selected heights: ${peak==null?'Unavailable':'${peak.toStringAsFixed(1)} mph'} · ${available.length} of ${readings.length} heights available',style:theme.textTheme.bodySmall),
          _hourDetails(context,f,hour,limit),
        ]))),
        Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text('Flight outlook',style:theme.textTheme.titleMedium),Text(_outlook(f,limit)),const SizedBox(height:8),Text('Terrain elevation: ${f.elevation.round()} m · Updated ${f.saved.toLocal()} · cached for 3 hours',style:theme.textTheme.bodySmall)]))),
      ]else if(_loading)const Center(child:Padding(padding:EdgeInsets.all(28),child:CircularProgressIndicator()))else const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Choose a location and load a forecast.'))),
      Text('Weather data via Open-Meteo · NOAA GFS · CC BY 4.0. Wind readings are interpolated from model levels. Unsupported heights remain unavailable; no extrapolation is performed. Gusts are surface-only, not high-altitude gust forecasts. Planning information only—not a guarantee of safe flying conditions.',style:theme.textTheme.bodySmall),
    ]))));
  }

  Widget _windLegend(Color color,String label)=>Row(mainAxisSize:MainAxisSize.min,children:[
    Container(width:9,height:9,decoration:BoxDecoration(color:color,shape:BoxShape.circle)),
    const SizedBox(width:5),Text(label,style:Theme.of(context).textTheme.bodySmall),
  ]);

}
class _Place{const _Place(this.label,this.lat,this.lon);final String label;final double lat,lon;factory _Place.fromJson(Map<String,dynamic> j)=>_Place([j['name'],j['admin1'],j['country']].whereType<String>().join(', '),(j['latitude'] as num).toDouble(),(j['longitude'] as num).toDouble());}
class _Sample{const _Sample(this.height,this.speed,this.direction);final double height,speed;final double? direction;}
class _Reading{const _Reading(this.altitude,this.speed,this.direction);final double altitude;final double? speed,direction;}
class _Forecast{const _Forecast(this.times,this.profiles,this.readings,this.altitudes,this.gusts,this.temps,this.saved,this.elevation,this.utcOffsetSeconds);final List<DateTime> times;final List<List<_Sample>> profiles;final List<List<_Reading>> readings;final List<double> altitudes;final List<double?> gusts,temps;final DateTime saved;final double elevation;final int utcOffsetSeconds;}
