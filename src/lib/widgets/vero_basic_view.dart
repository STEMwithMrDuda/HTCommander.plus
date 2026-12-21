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
import '../services/data_broker_client.dart';

class VeroBasicView extends StatefulWidget {
  const VeroBasicView({
    super.key,
    required this.deviceId,
    required this.onAdvanced,
  });

  final int deviceId;
  final VoidCallback onAdvanced;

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
    final freqAHz = freqModeActive && freqModeHz > 0 ? freqModeHz : a?.rxFreq;
    final selected = settings?.doubleChannel == 2 ? 'B' : 'A';
    String? rxVfo;
    final htStatus = status;
    if (htStatus != null && htStatus.isInRx && settings != null) {
      if (htStatus.currChId == settings.channelA) rxVfo = 'A';
      if (htStatus.currChId == settings.channelB) rxVfo = 'B';
    }
    return {
      'connected': state == 'Connected',
      'freqA': freqAHz == null || freqAHz <= 0 ? null : freqAHz / 1000000,
      'freqB': b == null ? null : b.rxFreq / 1000000,
      'selected': selected,
      'dualWatch': settings?.doubleChannel != null && settings!.doubleChannel != 0,
      'scanning': settings?.scan ?? false,
      'squelchLevel': settings?.squelchLevel ?? 0,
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
      if (action == 'openSettings') {
        widget.onAdvanced();
        _broker.dispatch(deviceId: 0, name: 'RequestOpenSettings', data: true, store: false);
        return;
      }
      if (action == 'openTab') {
        final tab = data['tab'] as String?;
        if (tab == null) return;
        widget.onAdvanced();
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
          final freqHz = (data['freqHz'] as num?)?.toInt();
          if (freqHz == null) return;
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: 'VfoTune',
            data: {'freqHz': freqHz, 'am': false, 'wide': false},
            store: false,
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
          const Text('The VERO Basic interface is currently supported on Android, iOS and macOS. Use Advanced on this platform.', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: widget.onAdvanced, child: const Text('Open Advanced interface')),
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
          OutlinedButton(onPressed: widget.onAdvanced, child: const Text('Open Advanced interface')),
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
            const Expanded(child: Text('Basic radio interface', style: TextStyle(fontWeight: FontWeight.w600))),
            TextButton(onPressed: widget.onAdvanced, child: const Text('Advanced')),
          ]),
        ),
      ),
      Expanded(child: WebViewWidget(controller: _controller!)),
    ]);
  }
}
