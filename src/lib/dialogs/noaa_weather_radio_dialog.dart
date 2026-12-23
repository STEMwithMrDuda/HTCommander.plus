/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0

Native controls for the radio's built-in NOAA Weather Radio tuner. NOAA uses
the radio's reserved channel 254 and does not create or overwrite a memory.
*/
import 'package:flutter/material.dart';
import '../models/radio_models.dart';
import '../radio/radio_models.dart' as radio;
import '../services/bluetooth_service.dart';
import '../services/data_broker_client.dart';

const List<({String frequency, String label})> _noaaChannels = [
  (frequency: '162.400 MHz', label: 'WX2'),
  (frequency: '162.425 MHz', label: 'WX4'),
  (frequency: '162.450 MHz', label: 'WX5'),
  (frequency: '162.475 MHz', label: 'WX3'),
  (frequency: '162.500 MHz', label: 'WX6'),
  (frequency: '162.525 MHz', label: 'WX7'),
  (frequency: '162.550 MHz', label: 'WX1'),
];
const String _restoreKey = 'PlusNoaaRestoreByRadio';

bool _noaaDialogOpen = false;

Future<void> showNoaaWeatherRadioDialog(BuildContext context, {required int deviceId}) {
  if (_noaaDialogOpen) return Future<void>.value();
  _noaaDialogOpen = true;
  return showDialog<void>(
    context: context,
    builder: (context) => _NoaaWeatherRadioDialog(deviceId: deviceId),
  ).whenComplete(() => _noaaDialogOpen = false);
}

class _NoaaWeatherRadioDialog extends StatefulWidget {
  final int deviceId;
  const _NoaaWeatherRadioDialog({required this.deviceId});
  @override
  State<_NoaaWeatherRadioDialog> createState() => _NoaaWeatherRadioDialogState();
}

class _NoaaWeatherRadioDialogState extends State<_NoaaWeatherRadioDialog> {
  final DataBrokerClient _broker = DataBrokerClient();
  bool _busy = false;
  String? _state;
  Map<String, dynamic>? _info;
  RadioHtStatus? _htStatus;
  RadioLockState? _lockState;
  radio.RadioSettings? _settings;

  @override
  void initState() {
    super.initState();
    if (widget.deviceId <= 0) return;
    _state = _broker.getValue<String>(widget.deviceId, 'State');
    final info = _broker.getValueDynamic(widget.deviceId, 'Info');
    if (info is Map) _info = Map<String, dynamic>.from(info);
    _htStatus = _broker.getJsonValue<RadioHtStatus>(
      widget.deviceId, 'HtStatus', (json) => RadioHtStatus.fromJson(json),
    );
    _lockState = _broker.getJsonValue<RadioLockState>(
      widget.deviceId, 'LockState', (json) => RadioLockState.fromJson(json),
    );
    _settings = BluetoothService().radioInstance(widget.deviceId)?.settings;
    _broker.subscribe(deviceId: widget.deviceId, name: 'State', callback: _onState);
    _broker.subscribe(deviceId: widget.deviceId, name: 'Info', callback: _onInfo);
    _broker.subscribe(deviceId: widget.deviceId, name: 'HtStatus', callback: _onHtStatus);
    _broker.subscribe(deviceId: widget.deviceId, name: 'LockState', callback: _onLockState);
    _broker.subscribe(deviceId: widget.deviceId, name: 'Settings', callback: _onSettings);
  }

  @override
  void dispose() {
    for (final name in ['State', 'Info', 'HtStatus', 'LockState', 'Settings']) {
      _broker.unsubscribe(widget.deviceId, name);
    }
    _broker.dispose();
    super.dispose();
  }

  bool get _connected => _state == 'Connected';
  bool get _supported => _info?['supportNoaa'] == true;
  bool get _locked => _lockState?.isLocked == true;
  bool get _active => (_htStatus?.currChId ?? 0) >= 254;
  int get _selectedChannel => _settings?.noaaCh ?? -1;
  String get _radioKey {
    final mac = (_broker.getValue<String>(widget.deviceId, 'MacAddress', '') ?? '').trim().toUpperCase();
    return mac.isEmpty ? 'device-${widget.deviceId}' : mac;
  }
  Map<String, Object?> get _restoreMap {
    final raw = _broker.getValueDynamic(0, _restoreKey);
    return raw is Map ? Map<String, Object?>.from(raw) : <String, Object?>{};
  }
  bool get _hasSavedChannel => _restoreMap[_radioKey] is Map;

  void _onState(int id, String name, Object? data) {
    if (mounted && id == widget.deviceId) setState(() => _state = data as String?);
  }
  void _onInfo(int id, String name, Object? data) {
    if (mounted && id == widget.deviceId) {
      setState(() => _info = data is Map ? Map<String, dynamic>.from(data) : null);
    }
  }
  void _onHtStatus(int id, String name, Object? data) {
    if (!mounted || id != widget.deviceId || data is! Map<String, dynamic>) return;
    setState(() => _htStatus = RadioHtStatus.fromJson(data));
  }
  void _onLockState(int id, String name, Object? data) {
    if (!mounted || id != widget.deviceId || data is! Map<String, dynamic>) return;
    setState(() => _lockState = RadioLockState.fromJson(data));
  }
  void _onSettings(int id, String name, Object? data) {
    if (!mounted || id != widget.deviceId) return;
    final value = BluetoothService().radioInstance(widget.deviceId)?.settings;
    if (value != null) setState(() => _settings = value);
  }
  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _selectChannel(int channel) async {
    if (channel < 0 || channel >= _noaaChannels.length) return;
    if (!_connected || !_supported) {
      _message('Connect a radio that supports built-in NOAA Weather Radio.');
      return;
    }
    if (_locked) {
      _message('NOAA monitoring is unavailable while another radio operation is active.');
      return;
    }
    final settings = BluetoothService().radioInstance(widget.deviceId)?.settings;
    if (settings == null) {
      _message('Radio settings are not available yet. Try again in a moment.');
      return;
    }
    setState(() => _busy = true);
    try {
      final restore = _restoreMap;
      if (settings.channelA < 254 && !_active) {
        restore[_radioKey] = {
          'channelA': settings.channelA,
          'doubleChannel': settings.doubleChannel,
          'wxMode': settings.wxMode,
          'noaaCh': settings.noaaCh,
        };
        _broker.dispatch(deviceId: 0, name: _restoreKey, data: restore, store: true);
      }
      _broker.dispatch(
        deviceId: widget.deviceId,
        name: 'WriteSettings',
        data: settings.toByteArrayWith(
          channelA: 254, doubleChannel: 1, noaaCh: channel, wxMode: 1,
        ),
        store: false,
      );
      _message('Listening to NOAA Weather Radio ${channel + 1}.');
    } catch (error) {
      _message('Could not tune NOAA Weather Radio: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopMonitoring() async {
    if (!_connected || !_supported) return;
    if (_locked) {
      _message('NOAA monitoring cannot be changed while another radio operation is active.');
      return;
    }
    final saved = _restoreMap[_radioKey];
    if (saved is! Map) {
      _message('There is no saved VFO A channel to restore. Select a normal channel from the Radio page.');
      return;
    }
    final a = saved['channelA'], dual = saved['doubleChannel'];
    final mode = saved['wxMode'], channel = saved['noaaCh'];
    if (a is! int || a < 0 || a > 253 ||
        dual is! int || dual < 0 || dual > 3 ||
        mode is! int || mode < 0 || mode > 3 ||
        channel is! int || channel < 0 || channel > 15) {
      _message('The saved VFO A settings are incomplete. Select a normal channel manually.');
      return;
    }
    final settings = BluetoothService().radioInstance(widget.deviceId)?.settings;
    if (settings == null) {
      _message('Radio settings are not available yet. Try again in a moment.');
      return;
    }
    setState(() => _busy = true);
    try {
      _broker.dispatch(
        deviceId: widget.deviceId,
        name: 'WriteSettings',
        data: settings.toByteArrayWith(
          channelA: a, doubleChannel: dual, noaaCh: channel, wxMode: mode,
        ),
        store: false,
      );
      final restore = _restoreMap..remove(_radioKey);
      _broker.dispatch(deviceId: 0, name: _restoreKey, data: restore, store: true);
      _message('Restored your previous VFO A channel.');
    } catch (error) {
      _message('Could not restore VFO A: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canControl = _connected && _supported && !_locked && !_busy;
    return AlertDialog(
      title: const Row(children: [
        Icon(Icons.cell_tower), SizedBox(width: 10),
        Expanded(child: Text('NOAA Weather Radio')),
      ]),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                !_connected
                    ? 'Connect a radio to check NOAA Weather Radio support.'
                    : !_supported
                    ? 'This radio does not report native NOAA Weather Radio support.'
                    : _locked
                    ? 'The radio is busy with another operation.'
                    : _active
                    ? 'Receive-only monitoring is active. Selected: ${_selectedChannel >= 0 && _selectedChannel < _noaaChannels.length ? _noaaChannels[_selectedChannel].label : 'unknown channel'}.'
                    : 'Select one of the seven standard NOAA broadcast channels.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'This uses the radio’s built-in weather receiver. It does not transmit, decode SAME alerts, or generate text alerts.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < _noaaChannels.length; i++)
                Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    enabled: canControl,
                    leading: CircleAvatar(
                      radius: 18,
                      child: Text(
                        _noaaChannels[i].label,
                        style: theme.textTheme.labelSmall?.copyWith(fontSize: 9),
                      ),
                    ),
                    title: Text(_noaaChannels[i].label),
                    subtitle: Text(_noaaChannels[i].frequency),
                    trailing: _active && _selectedChannel == i
                        ? Icon(Icons.graphic_eq, color: theme.colorScheme.primary)
                        : const Icon(Icons.chevron_right),
                    onTap: canControl ? () => _selectChannel(i) : null,
                  ),
                ),
              if (_active) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: canControl && _hasSavedChannel ? _stopMonitoring : null,
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('Stop and restore previous channel'),
                  ),
                ),
                if (!_hasSavedChannel)
                  Text(
                    'No previous channel was saved by this session. Choose a normal channel on the Radio page to leave weather mode.',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (!_connected)
          TextButton(
            onPressed: () {
              _broker.dispatch(
                deviceId: 1,
                name: 'RadioConnect',
                data: true,
                store: false,
              );
              Navigator.of(context).pop();
            },
            child: const Text('Connect radio'),
          ),
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('Close')),
      ],
    );
  }
}
