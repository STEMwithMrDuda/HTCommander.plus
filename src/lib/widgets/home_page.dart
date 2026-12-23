import 'dart:async';

import 'package:flutter/material.dart';

import '../aprs/aprs_events.dart';
import '../aprs/aprs_link_policy.dart';
import '../aprs/aprs_packet.dart';
import '../aprs/weather_data.dart';
import '../dialogs/aprs_weather_dialog.dart';
import '../radio/radio_models.dart';
import '../services/data_broker_client.dart';

/// Home dashboard integrated with the existing APRS receive and transmit paths.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onNavigate});

  final ValueChanged<String> onNavigate;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _WeatherReport {
  const _WeatherReport({
    required this.station,
    required this.weather,
    required this.received,
    required this.fromAprsIs,
  });

  final String station;
  final WeatherData weather;
  final DateTime received;
  final bool fromAprsIs;
}

class _HomePageState extends State<HomePage> {
  static const _weatherIntervals = <int, String>{
    0: 'Off',
    30: '30 minutes',
    60: '1 hour',
    120: '2 hours',
    240: '4 hours',
  };

  final DataBrokerClient _broker = DataBrokerClient();
  final Map<String, _WeatherReport> _weatherByStation = {};
  Timer? _weatherTimer;
  int _autoIntervalMinutes = 0;
  int? _lastAutoRequestMs;
  bool _requestingWeather = false;

  @override
  void initState() {
    super.initState();
    _autoIntervalMinutes =
        _broker.getValue<int>(0, 'WxBotAutoIntervalMinutes', 0) ?? 0;
    _lastAutoRequestMs = _broker.getValue<int>(0, 'WxBotLastAutoRequest', null);
    _broker.subscribe(deviceId: 1, name: 'AprsFrame', callback: _onAprsFrame);
    _broker.subscribe(deviceId: 1, name: 'AprsPacketList', callback: _onAprsPacketList);
    _broker.subscribe(deviceId: 1, name: 'AprsStoreReady', callback: _onAprsStoreReady);
    _broker.subscribe(deviceId: 0, name: 'WxBotAutoIntervalMinutes',
      callback: (_, _, value) {
        if (!mounted || value is! int) return;
        setState(() => _autoIntervalMinutes = _weatherIntervals.containsKey(value) ? value : 0);
      });
    _broker.subscribe(deviceId: 0, name: 'WxBotLastAutoRequest',
      callback: (_, _, value) {
        if (!mounted) return;
        setState(() => _lastAutoRequestMs = value is int ? value : null);
      });

    // Restore the latest received weather packets from the existing APRS history.
    _broker.dispatch(deviceId: 1, name: 'RequestAprsPackets', data: null, store: false);
    _weatherTimer = Timer.periodic(const Duration(seconds: 30), (_) => _checkWeatherSchedule());
    if (_autoIntervalMinutes > 0 && _lastAutoRequestMs == null) {
      _saveLastAutoRequest(DateTime.now());
    }
  }

  @override
  void dispose() {
    _weatherTimer?.cancel();
    _broker.dispose();
    super.dispose();
  }

  void _onAprsStoreReady(int deviceId, String name, Object? data) {
    _broker.dispatch(deviceId: 1, name: 'RequestAprsPackets', data: null, store: false);
  }

  void _onAprsPacketList(int deviceId, String name, Object? data) {
    if (data is! List) return;
    for (final item in data) {
      if (item is AprsPacket) _rememberWeather(item, historical: true);
    }
    if (mounted) setState(() {});
  }

  void _onAprsFrame(int deviceId, String name, Object? data) {
    if (data is! AprsFrameEventArgs || data.historical || !data.ax25Packet.incoming) return;
    _rememberWeather(data.aprsPacket);
    if (mounted) setState(() {});
  }

  void _rememberWeather(AprsPacket packet, {bool historical = false}) {
    if (packet.packet?.incoming != true) return;
    final weather = packet.weather;
    if (weather == null || !weather.hasData || packet.sourceCallsignWithId.isEmpty) return;
    final received = packet.timeStamp ?? packet.packet?.time ?? DateTime.now();
    final station = packet.sourceCallsignWithId.toUpperCase();
    final previous = _weatherByStation[station];
    if (previous != null && !received.isAfter(previous.received)) return;
    _weatherByStation[station] = _WeatherReport(
      station: station,
      weather: weather,
      received: received,
      fromAprsIs: packet.fromAprsIs,
    );
  }

  void _saveLastAutoRequest(DateTime time) {
    final value = time.millisecondsSinceEpoch;
    _lastAutoRequestMs = value;
    _broker.dispatch(deviceId: 0, name: 'WxBotLastAutoRequest', data: value);
  }

  void _setAutoInterval(int minutes) {
    final wasOff = _autoIntervalMinutes == 0;
    setState(() => _autoIntervalMinutes = minutes);
    _broker.dispatch(deviceId: 0, name: 'WxBotAutoIntervalMinutes', data: minutes);
    if (minutes > 0 && (wasOff || _lastAutoRequestMs == null)) {
      // Starting automatic requests begins a fresh interval; don't fire
      // immediately because an older manual request happened long ago.
      _saveLastAutoRequest(DateTime.now());
    }
  }

  void _checkWeatherSchedule() {
    if (!mounted || _autoIntervalMinutes <= 0 || _requestingWeather) return;
    final location = _broker.getValue<String>(0, 'WxBotLocation', '')?.trim() ?? '';
    if (location.isEmpty) return;
    final last = _lastAutoRequestMs;
    if (last == null) {
      _saveLastAutoRequest(DateTime.now());
      return;
    }
    final due = DateTime.fromMillisecondsSinceEpoch(last)
        .add(Duration(minutes: _autoIntervalMinutes));
    if (DateTime.now().isBefore(due)) return;
    _sendAutomaticWeatherRequest(location);
  }

  Future<void> _sendAutomaticWeatherRequest(String location) async {
    final radioId = _availableAprsRadio();
    // Never fall back to APRS-IS. Leave the request due so it can be retried
    // when an RF-capable radio becomes available.
    if (radioId == null || (_broker.getValue<int>(0, 'AllowTransmit', 1) ?? 1) == 0) return;

    final timeOptions = [
      'today', 'tonight', 'tomorrow', 'tomorrow night', 'monday',
      'monday night', 'tuesday', 'tuesday night', 'wednesday',
      'wednesday night', 'thursday', 'thursday night', 'friday',
      'friday night', 'saturday', 'saturday night', 'sunday', 'sunday night',
    ];
    final reportOptions = ['brief', 'full', 'current', 'metar', 'cwop'];
    final timeIndex = (_broker.getValue<int>(0, 'WxBotTime', 0) ?? 0)
        .clamp(0, timeOptions.length - 1).toInt();
    final reportIndex = (_broker.getValue<int>(0, 'WxBotReport', 0) ?? 0)
        .clamp(0, reportOptions.length - 1).toInt();
    final message = '$location ${timeOptions[timeIndex]} ${reportOptions[reportIndex]}';

    _requestingWeather = true;
    _saveLastAutoRequest(DateTime.now());
    _broker.dispatch(
      deviceId: 1,
      name: 'SendAprsMessage',
      data: AprsSendMessageData(
        destination: 'WXBOT',
        message: message,
        radioDeviceId: radioId,
        policy: AprsLinkPolicy.rfOnly,
      ),
      store: false,
    );
    _requestingWeather = false;
  }

  int? _availableAprsRadio() {
    final raw = _broker.getValueDynamic(1, 'ConnectedRadios', null);
    if (raw is! List) return null;
    // Prefer APRS satellite mode, otherwise use the first connected radio with
    // a loaded APRS channel that is not locked by another subsystem.
    for (final satellitePass in [true, false]) {
      for (final item in raw) {
        if (item is! Map || item['DeviceId'] is! int) continue;
        final id = item['DeviceId'] as int;
        if (_broker.getValue<String>(id, 'State') != 'Connected') continue;
        final lock = _broker.getValueDynamic(id, 'LockState', null);
        final locked = lock is Map && (lock['isLocked'] ?? lock['IsLocked']) == true;
        final usage = lock is Map ? (lock['usage'] ?? lock['Usage']) : null;
        final isSatellite = locked && usage == 'APRSSat';
        if (satellitePass != isSatellite) continue;
        if (locked && usage != 'APRSSat' && usage != 'Digipeater') continue;
        if (isSatellite) return id;
        if (!(_broker.getValue<bool>(id, 'AllChannelsLoaded', false) ?? false)) continue;
        final channels = _broker.getJsonListValue<RadioChannelInfo>(
          id, 'Channels', (json) => RadioChannelInfo.fromJson(json),
        );
        if (channels?.any((channel) => channel.name == 'APRS') == true) return id;
      }
    }
    return null;
  }

  Future<void> _requestWeatherNow() async {
    if (_requestingWeather) return;
    final message = await showAprsWeatherDialog(context);
    if (!mounted || message == null) return;
    if ((_broker.getValue<int>(0, 'AllowTransmit', 1) ?? 1) == 0) {
      _showMessage('APRS transmission is disabled in settings.');
      return;
    }
    final radioId = _availableAprsRadio();
    if (radioId == null) {
      _showMessage('Connect a radio with an APRS channel to request weather over RF.');
      return;
    }
    _broker.dispatch(
      deviceId: 1,
      name: 'SendAprsMessage',
      data: AprsSendMessageData(
        destination: 'WXBOT',
        message: message,
        radioDeviceId: radioId,
        policy: AprsLinkPolicy.rfOnly,
      ),
      store: false,
    );
    _saveLastAutoRequest(DateTime.now());
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _ageLabel(DateTime time) {
    final age = DateTime.now().difference(time);
    if (age.inMinutes < 1) return 'Just received';
    if (age.inHours < 1) return '${age.inMinutes} min ago';
    if (age.inDays < 1) return '${age.inHours} hr ago';
    return '${age.inDays} days ago';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reports = _weatherByStation.values.toList()
      ..sort((a, b) => b.received.compareTo(a.received));
    final newest = reports.take(4).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Welcome to Reach.beta', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 6),
            Text(
              'Your radio, APRS activity, maps, and weather tools in one place.',
              style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            Card(
              margin: EdgeInsets.zero,
              color: scheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.cloud_outlined, size: 28, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(child: Text('APRS weather', style: theme.textTheme.titleLarge)),
                      IconButton(
                        tooltip: 'Open weather radar',
                        onPressed: () => widget.onNavigate('Map'),
                        icon: const Icon(Icons.radar),
                      ),
                    ]),
                    if (newest.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No APRS weather reports received yet. Reports appear here when a weather station is heard.',
                          style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      )
                    else
                      ...newest.map((report) => Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(child: Text(report.station, style: theme.textTheme.titleMedium)),
                              Text(report.fromAprsIs ? 'APRS-IS' : 'RF',
                                style: theme.textTheme.labelMedium?.copyWith(color: scheme.primary)),
                            ]),
                            const SizedBox(height: 3),
                            Text(report.weather.toReadableString()),
                            const SizedBox(height: 3),
                            Text(_ageLabel(report.received),
                              style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                          ],
                        ),
                      )),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(child: FilledButton.icon(
                          onPressed: _requestingWeather ? null : _requestWeatherNow,
                          icon: const Icon(Icons.cloud_download_outlined),
                          label: const Text('Request from WXBOT'),
                        )),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(child: Text('Automatic RF request')),
                        DropdownButton<int>(
                          value: _weatherIntervals.containsKey(_autoIntervalMinutes)
                              ? _autoIntervalMinutes : 0,
                          items: _weatherIntervals.entries.map((entry) =>
                            DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
                          onChanged: (value) { if (value != null) _setAutoInterval(value); },
                        ),
                      ],
                    ),
                    if (_autoIntervalMinutes > 0)
                      Text(
                        'Uses the saved WXBOT location and report settings. RF only; requests wait until an APRS radio is available and unlocked.',
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Quick access', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: wide ? 3 : 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: wide ? 2.0 : 1.55,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _HomeShortcut(icon: Icons.forum_outlined, title: 'APRS',
                  subtitle: 'Messages and stations', onTap: () => widget.onNavigate('APRS')),
                _HomeShortcut(icon: Icons.map_outlined, title: 'Map',
                  subtitle: 'Stations and radar layers', onTap: () => widget.onNavigate('Map')),
                _HomeShortcut(icon: Icons.graphic_eq, title: 'Audio',
                  subtitle: 'Audio tools', onTap: () => widget.onNavigate('Audio')),
                _HomeShortcut(icon: Icons.receipt_long_outlined, title: 'Packets',
                  subtitle: 'Packet activity', onTap: () => widget.onNavigate('Packets')),
                _HomeShortcut(icon: Icons.contacts_outlined, title: 'Contacts',
                  subtitle: 'Your address book', onTap: () => widget.onNavigate('Contacts')),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _HomeShortcut extends StatelessWidget {
  const _HomeShortcut({required this.icon, required this.title,
    required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: scheme.primary, size: 25),
              const SizedBox(height: 8),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}
