/*
Copyright 2026 HTCommander.plus contributors
Licensed under the Apache License, Version 2.0.
*/
// Hosts the approved VERO HTML unchanged and routes supported controls into
// HTCommander's existing DataBroker. Unsupported controls are explicitly
// disabled rather than simulated as if they operated the radio.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/radio_models.dart';
import '../dialogs/fm_radio_dialog.dart';
import '../dialogs/vfo_frequency_dialog.dart';
import '../services/data_broker_client.dart';

class VeroBasicView extends StatefulWidget {
  const VeroBasicView({
    super.key,
    required this.deviceId,
    required this.onClassic,
  });

  final int deviceId;
  final VoidCallback onClassic;

  @override
  State<VeroBasicView> createState() => _VeroBasicViewState();
}

class _VeroBasicViewState extends State<VeroBasicView> {
  DataBrokerClient _broker = DataBrokerClient();
  WebViewController? _controller;

  bool get _supportsWebView => !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
       defaultTargetPlatform == TargetPlatform.iOS ||
       defaultTargetPlatform == TargetPlatform.macOS);
  bool _pageReady = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_supportsWebView) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..addJavaScriptChannel('VeroBridge', onMessageReceived: _onBridgeMessage)
        ..setNavigationDelegate(NavigationDelegate(
          onPageFinished: (_) {
            _pageReady = true;
            _publishState();
          },
          onWebResourceError: (error) {
            if (mounted && error.isForMainFrame == true) {
              setState(() => _error = error.description);
            }
          },
        ));
      _loadPage();
    }
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant VeroBasicView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deviceId != widget.deviceId) {
      _broker.dispose();
      _broker = DataBrokerClient();
      _subscribe();
      _publishState();
    }
  }

  Future<void> _loadPage() async {
    try {
      await _controller?.loadFlutterAsset('assets/vero/vero-basic-radio.html');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  void _subscribe() {
    if (widget.deviceId <= 0) return;
    _broker.subscribeMultiple(
      deviceId: widget.deviceId,
      names: ['State', 'Settings', 'HtStatus', 'Channels', 'VfoChannels', 'FreqModeFreq', 'FreqModeActive'],
      callback: (_, __, ___) => _publishState(),
    );
    _broker.subscribe(
      deviceId: 1,
      name: 'ConnectedRadios',
      callback: (_, __, ___) => _publishState(),
    );
  }

  Map<String, Object?> _stateSnapshot() {
    if (widget.deviceId <= 0) {
      return {
        'connected': false,
        'freqA': null,
        'freqB': null,
        'selected': 'A',
        'dualWatch': false,
        'scanning': false,
        'squelchLevel': 0,
        'channels': <Object?>[],
        'transmitting': false,
      };
    }
    final state = _broker.getValue<String>(widget.deviceId, 'State', 'Disconnected') ?? 'Disconnected';
    final settings = _broker.getJsonValue<RadioSettings>(
      widget.deviceId, 'Settings', RadioSettings.fromJson,
    );
    final status = _broker.getJsonValue<RadioHtStatus>(
      widget.deviceId, 'HtStatus', RadioHtStatus.fromJson,
    );
    final channels = _broker.getJsonListValue<RadioChannelInfo>(
      widget.deviceId, 'Channels', RadioChannelInfo.fromJson,
    ) ?? const <RadioChannelInfo>[];
    RadioChannelInfo? channel(int index) {
      if (index < 0 || index >= channels.length) return null;
      return channels[index];
    }
    final a = settings == null ? null : channel(settings.channelA);
    final b = settings == null ? null : channel(settings.channelB);
    final freqModeActive = _broker.getValue<bool>(widget.deviceId, 'FreqModeActive', false) ?? false;
    final freqModeHz = _broker.getValue<int>(widget.deviceId, 'FreqModeFreq', 0) ?? 0;

    // Prefer the radio's actual VFO frequency fields. Channel records are only
    // fallbacks: a VFO can be tuned independently of its channel assignment.
    var freqAHz = settings != null && settings.vfo1FreqHz > 0
        ? settings.vfo1FreqHz
        : a?.rxFreq;
    var freqBHz = settings != null && settings.vfo2FreqHz > 0
        ? settings.vfo2FreqHz
        : b?.rxFreq;

    // Frequency mode belongs to the VFO selected by the radio firmware.
    // Do not always overwrite A; VFO X identifies which VFO is in frequency mode.
    if (freqModeActive && freqModeHz > 0 && settings != null) {
      if (settings.vfoX == 2) {
        freqBHz = freqModeHz;
      } else {
        freqAHz = freqModeHz;
      }
    }

    // HT status is the live source of the selected VFO; Settings can lag
    // briefly while the radio applies a channel/VFO switch.
    final selectedVfoIndex =
        status?.doubleChannel.index ?? settings?.doubleChannel ?? 1;
    final selected = selectedVfoIndex == 2 ? 'B' : 'A';
    String? rxVfo;
    if (settings != null && status != null) {
      final displayedVfo = status.displayedVfo(settings);
      // Keep manual VFO selection distinct from the temporary receive highlight.
      if (displayedVfo != selectedVfoIndex &&
          (displayedVfo == 1 || displayedVfo == 2)) {
        rxVfo = displayedVfo == 2 ? 'B' : 'A';
      }
    }
    return {
      'connected': state == 'Connected',
      'freqA': freqAHz == null || freqAHz <= 0 ? null : freqAHz / 1000000,
      'freqB': freqBHz == null || freqBHz <= 0 ? null : freqBHz / 1000000,
      'selected': selected,
      'dualWatch': settings?.doubleChannel != null && settings!.doubleChannel != 0,
      'scanning': settings?.scan ?? false,
      'squelchLevel': settings?.squelchLevel ?? 0,
      // VFO power is stored on each channel record: max=High, med=Medium,
      // neither=Low. A missing/fixed channel stays unavailable in Modern.
      'powerA': a == null ? null : (a.txAtMaxPower ? 2 : (a.txAtMedPower ? 1 : 0)),
      'powerB': b == null ? null : (b.txAtMaxPower ? 2 : (b.txAtMedPower ? 1 : 0)),
      'powerFixedA': a?.fixedTxPower ?? false,
      'powerFixedB': b?.fixedTxPower ?? false,
      'channels': channels.map((c) => c.toJson()).toList(),
      'transmitting': status?.isInTx ?? false,
      'rxVfo': rxVfo,
    };
  }

  Future<void> _publishState() async {
    if (!_pageReady || !mounted) return;
    final encoded = jsonEncode(_stateSnapshot());
    await _controller?.runJavaScript('window.veroApplyNativeState($encoded);');
  }

  void _onBridgeMessage(JavaScriptMessage message) {
    try {
      final data = jsonDecode(message.message) as Map<String, dynamic>;
      final action = data['action'] as String?;
      if (action == 'fmRadio') {
        if (widget.deviceId <= 0) {
          _showMessage('Connect a radio before using FM broadcast radio.');
          return;
        }
        showFmRadioDialog(context, deviceId: widget.deviceId);
        return;
      }
      if (action == 'openSettings') {
        widget.onClassic();
        _broker.dispatch(deviceId: 0, name: 'RequestOpenSettings', data: true, store: false);
        return;
      }
      if (action == 'openTab') {
        final tab = data['tab'] as String?;
        if (tab == null) return;
        widget.onClassic();
        _broker.dispatch(deviceId: 0, name: 'RequestSelectTab', data: tab, store: false);
        return;
      }
      if (action == 'connect') {
        _broker.dispatch(deviceId: 1, name: 'RadioConnect', data: true, store: false);
        return;
      }
      if (widget.deviceId <= 0) {
        _showMessage('Connect a radio before using radio controls.');
        return;
      }
      switch (action) {
        case 'selectVfo':
          final vfo = data['vfo'] == 'B' ? 2 : 1;
          _broker.dispatch(deviceId: widget.deviceId, name: 'SwitchVfo', data: vfo, store: false);
          break;
        case 'loadChannel':
          final channelId = (data['channelId'] as num?)?.toInt();
          final vfo = data['vfo'] == 'B' ? 'B' : 'A';
          if (channelId == null) return;
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: vfo == 'B' ? 'ChannelChangeVfoB' : 'ChannelChangeVfoA',
            data: channelId,
            store: false,
          );
          _broker.dispatch(deviceId: widget.deviceId, name: 'SwitchVfo', data: vfo == 'B' ? 2 : 1, store: false);
          break;
        case 'tune':
          // Reuse HTCommander's existing band-validated VFO tuning workflow.
          // The dialog checks the radio-reported FreqRanges before dispatching
          // the established VfoTune command; Modern supplies the keypad value.
          final freqHz = (data['freqHz'] as num?)?.toInt();
          showVfoFrequencyDialog(
            context,
            deviceId: widget.deviceId,
            initialFrequencyHz: freqHz,
          );
          break;
        case 'dualWatch':
          _broker.dispatch(deviceId: widget.deviceId, name: 'DualWatch', data: data['enabled'] == true, store: false);
          break;
        case 'scan':
          _broker.dispatch(deviceId: widget.deviceId, name: 'Scan', data: data['enabled'] == true, store: false);
          break;
        case 'squelch':
          final level = (data['level'] as num?)?.toInt();
          if (level == null) return;
          _broker.dispatch(deviceId: widget.deviceId, name: 'SetSquelchLevel', data: level.clamp(0, 9), store: false);
          break;
        case 'setPower':
          final settings = _broker.getJsonValue<RadioSettings>(
            widget.deviceId, 'Settings', RadioSettings.fromJson,
          );
          final channels = _broker.getJsonListValue<RadioChannelInfo>(
            widget.deviceId, 'Channels', RadioChannelInfo.fromJson,
          );
          final level = (data['level'] as num?)?.toInt();
          if (settings == null || channels == null || level == null ||
              level < 0 || level > 2) return;
          final vfoB = data['vfo'] == 'B';
          final channelId = vfoB ? settings.channelB : settings.channelA;
          RadioChannelInfo? channel;
          for (final item in channels) {
            if (item.channelId == channelId) {
              channel = item;
              break;
            }
          }
          if (channel == null) {
            _showMessage('Power control is available for loaded memory channels, not the free-tune VFO slot.');
            return;
          }
          if (channel.fixedTxPower) {
            _showMessage('Transmit power is fixed for this channel.');
            return;
          }
          // Match the existing channel editor's proven power encoding:
          // High = txAtMaxPower, Medium = txAtMedPower, Low = neither.
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: 'WriteChannel',
            data: channel.copyWith(
              txAtMaxPower: level == 2,
              txAtMedPower: level == 1,
            ),
            store: false,
          );
          break;
        default:
          _showMessage('This control is not connected to an existing HTCommander command yet.');
      }
    } catch (e) {
      _showMessage('Could not process radio control: $e');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _broker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_supportsWebView) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.info_outline, size: 40),
          const SizedBox(height: 12),
          const Text('The Modern interface is currently supported on Android, iOS and macOS. Use Classic on this platform.', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: widget.onClassic, child: const Text('Open Classic interface')),
        ]),
      ));
    }
    if (_error != null) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline, size: 40),
          const SizedBox(height: 12),
          Text('VERO interface could not load: $_error', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: widget.onClassic, child: const Text('Open Classic interface')),
        ]),
      ));
    }
    return Column(children: [
      Material(
        color: Theme.of(context).colorScheme.surface,
        child: SizedBox(
          height: 44,
          child: Row(children: [
            const SizedBox(width: 12),
            const Expanded(child: Text('Modern radio interface', style: TextStyle(fontWeight: FontWeight.w600))),
            TextButton(onPressed: widget.onClassic, child: const Text('Classic')),
          ]),
        ),
      ),
      Expanded(child: WebViewWidget(controller: _controller!)),
    ]);
  }
}
