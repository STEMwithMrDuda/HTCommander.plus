import 'dart:async';

import 'package:flutter/material.dart';

import '../aprs/aprs_events.dart';
import '../aprs/aprs_conversation.dart';
import '../aprs/aprs_packet.dart';
import '../aprs/packet_data_type.dart';
import '../aprs/wxbot_request.dart';
import '../dialogs/aprs_weather_dialog.dart';

import '../services/data_broker_client.dart';

/// A focused landing page that surfaces recent APRS weather and WXBOT
/// forecasts without duplicating the full APRS message experience.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab>
    with AutomaticKeepAliveClientMixin<HomeTab>, WidgetsBindingObserver {
  final DataBrokerClient _broker = DataBrokerClient();
  final Map<String, Map<String, Object?>> _weatherReports = {};
  final List<Map<String, Object?>> _forecasts = [];
  String _localCallsign = '';
  Timer? _wxBotAutoTimer;
  bool _wxBotAutoEnabled = false;
  int _wxBotAutoIntervalMinutes = 60;
  bool _appForeground = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appForeground = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _localCallsign = _broker.getValue<String>(0, 'CallSign', '') ?? '';
    _restoreWeatherHistory();
    _restoreForecastHistory();
    _broker.subscribe(
      deviceId: 0,
      name: 'PlusWxBotAuto',
      callback: (_, _, data) => _configureWxBotAuto(data),
    );
    _configureWxBotAuto(_broker.getValueDynamic(0, 'PlusWxBotAuto'));
    _broker.subscribe(
      deviceId: 0,
      name: 'CallSign',
      callback: (_, _, data) {
        if (data is! String || _samePeer(data, _localCallsign)) return;
        _localCallsign = data;
        _forecasts.clear();
        _restoreForecastHistory();
        if (mounted) setState(() {});
      },
    );
    _broker.subscribe(
      deviceId: 1,
      name: 'AprsStoreReady',
      callback: (_, _, _) => _requestRfHistory(),
    );
    _broker.subscribe(
      deviceId: 1,
      name: 'AprsIsStoreReady',
      callback: (_, _, _) => _requestInternetHistory(),
    );
    _broker.subscribe(
      deviceId: 1,
      name: 'AprsPacketList',
      callback: (_, _, data) => _handlePacketList(data),
    );
    _broker.subscribe(
      deviceId: 1,
      name: 'AprsIsPacketList',
      callback: (_, _, data) => _handlePacketList(data),
    );
    _broker.subscribe(
      deviceId: 1,
      name: 'AprsFrame',
      callback: (_, _, data) {
        if (data is AprsFrameEventArgs) {
          _handlePacket(data.aprsPacket, incoming: data.ax25Packet.incoming);
        }
      },
    );
    _broker.dispatch(
      deviceId: 1,
      name: 'RequestAprsPackets',
      data: null,
      store: false,
    );
    _broker.dispatch(
      deviceId: 1,
      name: 'RequestAprsIsPackets',
      data: null,
      store: false,
    );
  }

  void _restoreWeatherHistory() {
    final raw = _broker.getValueDynamic(0, 'PlusWeatherReports');
    if (raw is! List) return;
    for (final item in raw) {
      if (item is! Map) continue;
      final report = Map<String, Object?>.from(item);
      final station = report['station'];
      final time = report['time'];
      final summary = report['summary'];
      if (station is! String || station.trim().isEmpty ||
          time is! String || DateTime.tryParse(time) == null ||
          summary is! String || summary.isEmpty) {
        continue;
      }
      _weatherReports[aprsPeerKey(station)] = report;
    }
  }

  void _restoreForecastHistory() {
    final raw = _broker.getValueDynamic(0, 'PlusWxBotForecasts');
    if (raw is! List) return;
    for (final item in raw) {
      if (item is Map) {
        final forecast = Map<String, Object?>.from(item);
        final addressee = forecast['addressee'];
        if (forecast['sender'] is String &&
            forecast['text'] is String &&
            forecast['time'] is String &&
            addressee is String &&
            _localCallsign.isNotEmpty &&
            _samePeer(addressee, _localCallsign)) {
          _forecasts.add(forecast);
        }
      }
    }
    if (_forecasts.length > 3) {
      _forecasts.removeRange(3, _forecasts.length);
    }
  }

  void _persistWeatherHistory() {
    final reports = _weatherReports.values.toList()
      ..sort((a, b) {
        final at = DateTime.tryParse(a['time'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bt = DateTime.tryParse(b['time'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return bt.compareTo(at);
      });
    _broker.dispatch(
      deviceId: 0,
      name: 'PlusWeatherReports',
      data: reports.take(50).toList(),
      store: true,
    );
  }

  void _persistForecastHistory() {
    _broker.dispatch(
      deviceId: 0,
      name: 'PlusWxBotForecasts',
      data: _forecasts.take(3).toList(),
      store: true,
    );
  }

  void _requestRfHistory() {
    _broker.dispatch(
      deviceId: 1,
      name: 'RequestAprsPackets',
      data: null,
      store: false,
    );
  }

  void _requestInternetHistory() {
    _broker.dispatch(
      deviceId: 1,
      name: 'RequestAprsIsPackets',
      data: null,
      store: false,
    );
  }

  void _handlePacketList(Object? data) {
    if (data is! List) return;
    var changed = false;
    for (final item in data) {
      if (item is AprsPacket) {
        changed = _handlePacket(
              item,
              incoming: item.packet?.incoming ?? true,
              notify: false,
            ) ||
            changed;
      }
    }
    if (changed) {
      _persistWeatherHistory();
      _persistForecastHistory();
    }
    if (changed && mounted) setState(() {});
  }

  bool _handlePacket(
    AprsPacket packet, {
    required bool incoming,
    bool notify = true,
  }) {
    var changed = false;
    final weather = packet.weather;
    final station = packet.sourceCallsignWithId.trim();
    final timestamp = packet.timeStamp ?? packet.packet?.time ?? DateTime.now();
    if (weather != null && weather.hasData && station.isNotEmpty) {
      final key = aprsPeerKey(station);
      final previous = _weatherReports[key];
      final previousTime = previous?['time'] is String
          ? DateTime.tryParse(previous!['time'] as String)
          : null;
      if (previousTime == null || timestamp.isAfter(previousTime)) {
        _weatherReports[key] = <String, Object?>{
          'station': station,
          'summary': weather.toReadableString(),
          'time': timestamp.toIso8601String(),
          'source': packet.fromAprsIs ? 'APRS-IS' : 'RF',
        };
        changed = true;
      }
    }

    if (incoming &&
        packet.dataType == PacketDataType.message &&
        station.toUpperCase().startsWith('WXBOT') &&
        _localCallsign.trim().isNotEmpty &&
        _samePeer(packet.messageData.addressee, _localCallsign)) {
      final forecast = <String, Object?>{
        'sender': station,
        'addressee': packet.messageData.addressee,
        'text': packet.messageData.msgText,
        'time': timestamp.toIso8601String(),
        'source': packet.fromAprsIs ? 'APRS-IS' : 'RF',
      };
      final duplicate = _forecasts.any(
        (item) => item['sender'] == forecast['sender'] &&
            item['text'] == forecast['text'] &&
            item['time'] == forecast['time'],
      );
      if (!duplicate) {
        _forecasts.insert(0, forecast);
        if (_forecasts.length > 3) {
          _forecasts.removeRange(3, _forecasts.length);
        }
        changed = true;
      }
    }

    if (changed && notify) {
      _persistWeatherHistory();
      _persistForecastHistory();
    }
    if (changed && notify && mounted) setState(() {});
    return changed;
  }

  bool _samePeer(String a, String b) => aprsPeerKey(a) == aprsPeerKey(b);

  List<Map<String, Object?>> get _reports {
    final result = _weatherReports.values.toList()
      ..sort((a, b) {
        final at = DateTime.tryParse(a['time'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bt = DateTime.tryParse(b['time'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return bt.compareTo(at);
      });
    return result.take(12).toList();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wxBotAutoTimer?.cancel();
    _broker.dispose();
    super.dispose();
  }

  void _configureWxBotAuto(Object? value) {
    _wxBotAutoTimer?.cancel();
    _wxBotAutoTimer = null;
    if (value is! Map) {
      _wxBotAutoEnabled = false;
      _wxBotAutoIntervalMinutes = 60;
      if (mounted) setState(() {});
      return;
    }
    _wxBotAutoEnabled = value['enabled'] == true;
    _wxBotAutoIntervalMinutes =
        normalizeWxBotAutoInterval(value['intervalMinutes']);
    if (_wxBotAutoEnabled) {
      // The first scheduled request is delayed by the chosen interval.
      _wxBotAutoTimer = Timer.periodic(
        Duration(minutes: _wxBotAutoIntervalMinutes),
        (_) => _requestAutomaticForecast(),
      );
    }
    if (mounted) setState(() {});
  }

  void _saveWxBotAuto() {
    final settings = <String, Object?>{
      'enabled': _wxBotAutoEnabled,
      'intervalMinutes': _wxBotAutoIntervalMinutes,
    };
    _broker.dispatch(
      deviceId: 0,
      name: 'PlusWxBotAuto',
      data: settings,
      store: true,
    );
  }

  Future<void> _configureForecast() async {
    await showAprsWeatherDialog(context);
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appForeground = state == AppLifecycleState.resumed;
  }

  void _requestAutomaticForecast() {
    if (!_wxBotAutoEnabled || !_appForeground || !mounted) return;
    _broker.dispatch(
      deviceId: 0,
      name: 'MainSelectTab',
      data: 'APRS',
      store: false,
    );
    _broker.dispatch(
      deviceId: 1,
      name: 'SendAutomaticWxBotFromHome',
      data: true,
      store: true,
    );
  }

  void _requestForecast() {
    // The APRS tab owns the established WXBOT dialog and send pipeline. Switch
    // to it, then retain the request until its lazy tab page is mounted.
    _broker.dispatch(
      deviceId: 0,
      name: 'MainSelectTab',
      data: 'APRS',
      store: false,
    );
    _broker.dispatch(
      deviceId: 1,
      name: 'RequestWxBotFromHome',
      data: true,
      store: true,
    );
  }

  String _ageLabel(Object? raw) {
    final time = raw is String ? DateTime.tryParse(raw) : null;
    if (time == null) return 'Time unavailable';
    final age = DateTime.now().difference(time);
    if (age.isNegative || age.inMinutes < 1) return 'Just now';
    if (age.inMinutes < 60) return '${age.inMinutes} min ago';
    if (age.inHours < 24) return '${age.inHours} hr ago';
    return '${age.inDays} days ago';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final reports = _reports;
    final forecasts = _forecasts;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Recent APRS weather', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Recent weather reports heard by your APRS station.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  Icons.map_outlined,
                  color: theme.colorScheme.primary,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Live APRS map', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 3),
                      Text(
                        'Explore stations, map layers, and the full set of marker actions.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: () => _broker.dispatch(
                    deviceId: 0,
                    name: 'MainSelectTab',
                    data: 'Map',
                    store: false,
                  ),
                  child: const Text('Open map'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.cloud_outlined, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('APRS weather stations',
                          style: theme.textTheme.titleMedium),
                    ),
                    Text('${reports.length}', style: theme.textTheme.labelLarge),
                  ],
                ),
                const SizedBox(height: 12),
                if (reports.isEmpty)
                  Text(
                    'Weather reports appear here when your station receives APRS weather packets.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  for (final report in reports) ...[
                    const Divider(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.wb_cloudy_outlined, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${report['station'] ?? 'Unknown station'}',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 3),
                              Text('${report['summary'] ?? ''}'),
                              const SizedBox(height: 3),
                              Text(
                                '${report['source'] ?? 'APRS'} · ${_ageLabel(report['time'])}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.cell_tower, color: theme.colorScheme.primary, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('NOAA Weather Radio', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 3),
                      Text(
                        'Listen to local weather broadcasts through a compatible connected radio.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: () {
                    _broker.dispatch(deviceId: 0, name: 'MainSelectTab', data: 'Radio', store: false);
                    _broker.dispatch(deviceId: 0, name: 'OpenNoaaWeatherDialog', data: true, store: true);
                  },
                  child: const Text('Listen'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.cloud_download_outlined,
                        color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('WXBOT forecast', style: theme.textTheme.titleMedium),
                    ),
                    FilledButton.icon(
                      onPressed: _requestForecast,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Request now'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const SizedBox(height: 8),
                Text(
                  'Request a forecast through your existing APRS message connection.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _configureForecast,
                        icon: const Icon(Icons.tune, size: 18),
                        label: const Text('Configure forecast'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _wxBotAutoIntervalMinutes,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'RF interval',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(value: 30, child: Text('30 min')),
                          DropdownMenuItem(value: 60, child: Text('1 hour')),
                          DropdownMenuItem(value: 120, child: Text('2 hours')),
                          DropdownMenuItem(value: 240, child: Text('4 hours')),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _wxBotAutoIntervalMinutes = value);
                          _saveWxBotAuto();
                        },
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Automatic RF forecasts'),
                  subtitle: const Text(
                    'Send a saved WXBOT request over RF at the selected interval.',
                  ),
                  value: _wxBotAutoEnabled,
                  onChanged: (value) {
                    setState(() => _wxBotAutoEnabled = value);
                    _saveWxBotAuto();
                  },
                ),
                if (forecasts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('WXBOT replies will appear here.'),
                  )
                else
                  for (final forecast in forecasts) ...[
                    const Divider(height: 16),
                    Text('${forecast['text'] ?? ''}'),
                    const SizedBox(height: 4),
                    Text(
                      '${forecast['sender'] ?? 'WXBOT'} · ${forecast['source'] ?? 'APRS'} · ${_ageLabel(forecast['time'])}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
