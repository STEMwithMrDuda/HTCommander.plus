import 'dart:async';

import 'package:flutter/material.dart';

import '../aprs/aprs_conversation.dart';
import '../aprs/aprs_events.dart';
import '../aprs/aprs_packet.dart';
import '../aprs/packet_data_type.dart';
import '../dialogs/aprs_weather_dialog.dart';
import '../services/data_broker_client.dart';

/// A weather-focused landing page that surfaces existing APRS weather and
/// WXBOT replies, while routing actions through HTCommander's native tabs.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab>
    with AutomaticKeepAliveClientMixin<HomeTab> {
  final DataBrokerClient _broker = DataBrokerClient();
  final Map<String, Map<String, Object?>> _weatherReports = {};
  final List<Map<String, Object?>> _forecasts = [];
  String _localCallsign = '';
  Timer? _wxBotTimer;
  bool _wxBotScheduleEnabled = false;
  int _wxBotScheduleIntervalMinutes = 60;
  DateTime? _lastScheduledWxBotRequest;
  String _wxBotScheduleStatus = 'Off';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _localCallsign = _broker.getValue<String>(0, 'CallSign', '') ?? '';
    _broker.subscribe(
      deviceId: 0,
      name: 'CallSign',
      callback: (_, _, data) {
        if (data is String && data != _localCallsign) {
          _localCallsign = data;
          _forecasts.clear();
          if (mounted) setState(() {});
        }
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
    _requestRfHistory();
    _requestInternetHistory();

    _wxBotScheduleEnabled =
        (_broker.getValue<int>(0, 'WxBotScheduleEnabled', 0) ?? 0) != 0;
    final savedInterval =
        _broker.getValue<int>(0, 'WxBotScheduleIntervalMinutes', 60) ?? 60;
    _wxBotScheduleIntervalMinutes =
        const [15, 30, 60, 180, 360, 720].contains(savedInterval)
            ? savedInterval
            : 60;
    final lastRequest =
        _broker.getValue<int>(0, 'WxBotLastScheduledRequest', 0) ?? 0;
    if (lastRequest > 0) {
      _lastScheduledWxBotRequest =
          DateTime.fromMillisecondsSinceEpoch(lastRequest);
    }
    _wxBotScheduleStatus = _wxBotScheduleEnabled ? 'Scheduled' : 'Off';
    _broker.subscribe(
      deviceId: 0,
      name: 'WxBotScheduleStatus',
      callback: (_, _, data) {
        if (data is String && mounted) {
          setState(() => _wxBotScheduleStatus = data);
        }
      },
    );
    _wxBotTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _checkWxBotSchedule(),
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
    if (changed && mounted) setState(() {});
  }

  bool _handlePacket(
    AprsPacket packet, {
    required bool incoming,
    bool notify = true,
  }) {
    var changed = false;
    final station = packet.sourceCallsignWithId.trim();
    final timestamp = packet.timeStamp ?? packet.packet?.time ?? DateTime.now();
    final weather = packet.weather;
    if (weather != null && weather.hasData && station.isNotEmpty) {
      final key = aprsPeerKey(station);
      final previous = _weatherReports[key];
      final previousTime = previous?['time'] is String
          ? DateTime.tryParse(previous!['time'] as String)
          : null;
      if (previousTime == null || timestamp.isAfter(previousTime)) {
        _weatherReports[key] = {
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
        aprsPeerKey(packet.messageData.addressee) ==
            aprsPeerKey(_localCallsign)) {
      final forecast = {
        'sender': station,
        'text': packet.messageData.msgText,
        'time': timestamp.toIso8601String(),
        'source': packet.fromAprsIs ? 'APRS-IS' : 'RF',
      };
      final duplicate = _forecasts.any(
        (item) =>
            item['sender'] == forecast['sender'] &&
            item['text'] == forecast['text'] &&
            item['time'] == forecast['time'],
      );
      if (!duplicate) {
        _forecasts.insert(0, forecast);
        if (_forecasts.length > 3) _forecasts.removeRange(3, _forecasts.length);
        changed = true;
      }
    }

    if (changed && notify && mounted) setState(() {});
    return changed;
  }

  List<Map<String, Object?>> get _reports {
    final reports = _weatherReports.values.toList()
      ..sort((a, b) {
        final at = DateTime.tryParse(a['time'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bt = DateTime.tryParse(b['time'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return bt.compareTo(at);
      });
    return reports.take(10).toList();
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

  void _openTab(String tab) {
    _broker.dispatch(
      deviceId: 0,
      name: 'MainSelectTab',
      data: tab,
      store: false,
    );
  }

  Future<void> _configureForecast() async {
    await showAprsWeatherDialog(context);
  }

  void _requestForecast() {
    // The APRS tab owns the existing WXBOT dialog, validation, routing and
    // transmit pipeline. Home only navigates there and requests that workflow.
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

  void _setWxBotScheduleEnabled(bool enabled) {
    setState(() {
      _wxBotScheduleEnabled = enabled;
      _wxBotScheduleStatus = enabled ? 'Scheduled' : 'Off';
    });
    _broker.dispatch(
      deviceId: 0,
      name: 'WxBotScheduleEnabled',
      data: enabled ? 1 : 0,
    );
    if (enabled && _lastScheduledWxBotRequest == null) {
      _lastScheduledWxBotRequest = DateTime.now();
      _persistLastScheduledRequest();
    }
  }

  void _setWxBotScheduleInterval(int? minutes) {
    if (minutes == null) return;
    setState(() => _wxBotScheduleIntervalMinutes = minutes);
    _broker.dispatch(
      deviceId: 0,
      name: 'WxBotScheduleIntervalMinutes',
      data: minutes,
    );
  }

  void _persistLastScheduledRequest() {
    _broker.dispatch(
      deviceId: 0,
      name: 'WxBotLastScheduledRequest',
      data: _lastScheduledWxBotRequest?.millisecondsSinceEpoch ?? 0,
    );
  }

  void _checkWxBotSchedule() {
    if (!_wxBotScheduleEnabled || !mounted) return;
    final now = DateTime.now();
    final last = _lastScheduledWxBotRequest;
    if (last == null) {
      _lastScheduledWxBotRequest = now;
      _persistLastScheduledRequest();
      return;
    }
    if (now.difference(last).inMinutes < _wxBotScheduleIntervalMinutes) {
      return;
    }

    // Advance before dispatch: one delayed interval produces at most one
    // request, never a backlog of missed transmissions.
    _lastScheduledWxBotRequest = now;
    _persistLastScheduledRequest();
    final location = _broker.getValue<String>(0, 'WxBotLocation', '') ?? '';
    final timeIndex = _broker.getValue<int>(0, 'WxBotTime', 0) ?? 0;
    final reportIndex = _broker.getValue<int>(0, 'WxBotReport', 0) ?? 0;
    final request = buildAprsWeatherRequestMessage(
      location: location,
      timeIndex: timeIndex,
      reportIndex: reportIndex,
    );
    if (request == null) {
      setState(() => _wxBotScheduleStatus =
          'Skipped: configure WXBOT location and report settings.');
      _broker.dispatch(
        deviceId: 0,
        name: 'WxBotScheduleStatus',
        data: _wxBotScheduleStatus,
      );
      return;
    }
    setState(() => _wxBotScheduleStatus = 'Submitting request…');
    _broker.dispatch(
      deviceId: 1,
      name: 'SendScheduledWxBotFromHome',
      data: {
        'message': request,
        'createdAt': now.millisecondsSinceEpoch,
      },
      store: true,
    );
  }

  @override
  void dispose() {
    _wxBotTimer?.cancel();
    _broker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final reports = _reports;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Home', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Recent weather and quick access to your radio features.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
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
                      child: Text('Recent APRS weather',
                          style: theme.textTheme.titleMedium),
                    ),
                    Text('${reports.length}',
                        style: theme.textTheme.labelLarge),
                  ],
                ),
                const SizedBox(height: 8),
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
                              Text('${report['station'] ?? 'Unknown station'}',
                                  style: theme.textTheme.titleSmall),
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
                Icon(Icons.cloud_download_outlined,
                    color: theme.colorScheme.primary, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('WXBOT forecast', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 3),
                      Text(
                        'Request a forecast through your existing APRS connection.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _requestForecast,
                  child: const Text('Request'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Automatic WXBOT requests'),
                  subtitle: const Text(
                    'Repeat the saved forecast request while HTCommander is running.',
                  ),
                  value: _wxBotScheduleEnabled,
                  onChanged: _setWxBotScheduleEnabled,
                ),
                if (_wxBotScheduleEnabled) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Expanded(child: Text('Request interval')),
                      DropdownButton<int>(
                        value: _wxBotScheduleIntervalMinutes,
                        items: const [
                          DropdownMenuItem(value: 15, child: Text('15 min')),
                          DropdownMenuItem(value: 30, child: Text('30 min')),
                          DropdownMenuItem(value: 60, child: Text('1 hour')),
                          DropdownMenuItem(value: 180, child: Text('3 hours')),
                          DropdownMenuItem(value: 360, child: Text('6 hours')),
                          DropdownMenuItem(value: 720, child: Text('12 hours')),
                        ],
                        onChanged: _setWxBotScheduleInterval,
                      ),
                    ],
                  ),
                  Text(
                    _wxBotScheduleStatus,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Android may delay requests while the app is backgrounded or closed.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_forecasts.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Recent WXBOT replies', style: theme.textTheme.titleMedium),
                  for (final forecast in _forecasts) ...[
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
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.map_outlined, color: theme.colorScheme.primary,
                    size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('APRS map', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 3),
                      Text(
                        'Open the existing full-featured map, including its layers and marker actions.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: () => _openTab('Map'),
                  child: const Text('Open'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _openTab('Radio'),
              icon: const Icon(Icons.radio),
              label: const Text('Radio'),
            ),
            OutlinedButton.icon(
              onPressed: () => _openTab('APRS'),
              icon: const Icon(Icons.message_outlined),
              label: const Text('APRS messages'),
            ),
            OutlinedButton.icon(
              onPressed: _configureForecast,
              icon: const Icon(Icons.tune),
              label: const Text('Configure WXBOT'),
            ),
          ],
        ),
      ],
    );
  }
}
