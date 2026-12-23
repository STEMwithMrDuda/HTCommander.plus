/*
Original HTCommander.plus Plus integration: Nick Duda, N9ASE.
Covered by the repository's PLUS-LICENSE.
HTCommander upstream code remains under its original Apache License 2.0.
*/
// Hosts the approved VERO HTML unchanged and routes supported controls into
// HTCommander's existing DataBroker. Unsupported controls are explicitly
// disabled rather than simulated as if they operated the radio.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../models/radio_models.dart';
import '../aprs/aprs_packet.dart';
import '../aprs/aprs_events.dart';
import '../aprs/aprs_link_policy.dart';
import '../aprs/wxbot_request.dart';
import '../aprs/packet_data_type.dart';
import '../gps/gps_data.dart';
import '../radio/radio_models.dart' as radio;
import '../radio/transmit_permission.dart';
import '../radio/aprs_arbitration.dart';
import '../radio/aprs_b_mode.dart';
import '../radio/aprs_frequency.dart';
import '../radio/vero_bridge_message.dart';
import '../dialogs/customize_tabs_dialog.dart';
import '../dialogs/fm_radio_dialog.dart';
import '../dialogs/radio_channel_dialog.dart';
import '../dialogs/aprs_configuration_dialog.dart';
import '../dialogs/vfo_frequency_dialog.dart';
import '../dialogs/repeaterbook_dialog.dart';
import '../services/data_broker_client.dart';
import '../services/bluetooth_service.dart';
import '../services/microphone_capture.dart';
import 'aprs_tab.dart';
import 'map_tab.dart';
import 'tab_visibility.dart';
import 'comms_tab.dart';

/// Returns true only for the Plus HTML bundled with this application.
///
/// The WebView JavaScript bridge is privileged. Never let a remote page or an
/// arbitrary local file inherit that bridge through an in-WebView navigation.
@visibleForTesting
bool isBundledVeroAssetUrl(
  String rawUrl, {
  TargetPlatform? platform,
}) {
  final Uri? uri = Uri.tryParse(rawUrl);
  if (uri == null || uri.scheme != 'file' || uri.host.isNotEmpty) {
    return false;
  }
  final String path = uri.path;
  const String suffix = '/flutter_assets/assets/vero/vero-basic-radio.html';
  switch (platform ?? defaultTargetPlatform) {
    case TargetPlatform.android:
      return path ==
          '/android_asset/flutter_assets/assets/vero/vero-basic-radio.html';
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
      return path.endsWith(suffix);
    default:
      return false;
  }
}

/// Reads the radio's advertised medium-power capability from its Info snapshot.
/// Missing/unknown capability is treated as unsupported so Plus never offers
/// a power mode the radio has not confirmed it can use.
@visibleForTesting
bool supportsVeroMediumPower(Object? rawInfo) =>
    rawInfo is Map && rawInfo['supportMediumPower'] == true;

/// Wattage labels are only verified for the VERO VR-N7500 product ID.
/// Other HTCommander-compatible radios keep the L/M/H controls without
/// inheriting another model's output-power ratings.
@visibleForTesting
bool hasVeroN7500PowerRatings(Object? rawInfo) =>
    rawInfo is Map && rawInfo['productId'] == 0x0001;

/// Talk-around is a per-memory-channel setting. Do not offer the edit on
/// temporary keypad VFO slots or the APRS channel, where changing repeater
/// offset behavior is not a useful Plus action.
@visibleForTesting
bool isVeroTalkAroundAvailable({
  required bool isMemoryChannel,
  required String channelName,
}) =>
    isMemoryChannel && channelName.trim().toUpperCase() != 'APRS';

/// Resolves a channel record for a VFO power write. Keypad VFO slots live
/// outside the ordinary memory-channel list, but the radio's existing
/// WriteChannel/READ_RF_CH path supports their channel IDs as well.
@visibleForTesting
radio.RadioChannelInfo? resolveVeroPowerChannel({
  required int channelIndex,
  required int channelCount,
  required List<radio.RadioChannelInfo> channels,
  required List<radio.RadioChannelInfo> vfoChannels,
}) {
  for (final channel in vfoChannels) {
    if (channel.channelId == channelIndex) return channel;
  }
  if (radio.isVfoChannelId(channelIndex, channelCount)) return null;
  if (channelIndex < 0 || channelIndex >= channels.length) return null;
  return channels[channelIndex];
}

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
  final BluetoothService _bluetooth = BluetoothService();
  WebViewController? _controller;

  // Matches AudioTab: software receive-volume controls are not available on
  // Web or iOS, where HTCommander has no supported radio audio channel.
  bool get _supportsAppAudioChannel =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.iOS;

  bool get _supportsWebView => !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
       defaultTargetPlatform == TargetPlatform.iOS ||
       defaultTargetPlatform == TargetPlatform.macOS);

  /// Android's default Texture Layer Hybrid Composition can fail to paint a
  /// WebView on some device/OS combinations. Plus is a full-screen primary
  /// surface, so prefer regular Hybrid Composition on Android: it avoids the
  /// SurfaceTexture rendering limitation at the cost of some compositing work.
  Widget _buildWebView() {
    final controller = _controller!;
    if (defaultTargetPlatform == TargetPlatform.android) {
      return WebViewWidget.fromPlatformCreationParams(
        params: AndroidWebViewWidgetCreationParams(
          controller: controller.platform,
          displayWithHybridComposition: true,
        ),
      );
    }
    return WebViewWidget(controller: controller);
  }

  bool _pageReady = false;
  String? _error;

  // TX-follow temporarily selects the VFO that is actually receiving so a
  // physical PTT press during the configured hold window uses that channel.
  bool _followEnabled = false;
  int _followHoldMs = 500;
  int? _manualVfoIndex;
  int? _followActiveVfo;
  Timer? _followTimer;
  bool _suppressFollowUntilRxEnds = false;
  final Map<String, Map<String, Object?>> _weatherReports = {};
  Timer? _wxBotAutoTimer;
  Timer? _wxBotPendingTimer;
  bool _wxBotAutoEnabled = false;
  bool _wxBotRequestPending = false;
  String? _wxBotPendingRequestId;
  Map<String, Object?> _aprsHomeSnapshot = const {
    'messages': <Object?>[],
    'activity': <Object?>[],
  };
  final Map<String, Map<String, Object?>> _homeStations = {};
  GpsData? _serialGps;
  RadioPosition? _radioGps;
  int? _pendingAprsBChannelId;
  int? _pendingAprsBFrequencyHz;
  bool _aprsBWriteAcknowledged = false;
  Timer? _aprsBWriteTimer;
  int? _aprsModeAutoCheckedDeviceId;
  int? _aprsModeExpectedBIndex;

  @override
  void initState() {
    super.initState();
    if (_supportsWebView) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..addJavaScriptChannel('VeroBridge', onMessageReceived: _onBridgeMessage)
        ..setNavigationDelegate(NavigationDelegate(
          onNavigationRequest: (request) {
            // The bridge exposes privileged radio controls. The only page
            // allowed to remain in this WebView is the bundled Plus asset;
            // external URLs must be opened outside this bridge (there are no
            // external links in the bundled page today).
            return isBundledVeroAssetUrl(request.url)
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          onPageFinished: (url) {
            if (!isBundledVeroAssetUrl(url)) {
              _pageReady = false;
              // Some WebView implementations report their initial empty
              // about:blank document before the bundled asset is loaded.
              if (url != 'about:blank') {
                unawaited(
                  _controller?.removeJavaScriptChannel('VeroBridge') ??
                      Future<void>.value(),
                );
                if (mounted) {
                  setState(() {
                    _error = 'Blocked an untrusted page inside the Plus WebView.';
                  });
                }
              }
              return;
            }
            _pageReady = true;
            _publishState();
            // Verify that the bundled document actually mounted. A successful
            // navigation callback alone does not prove the page has content.
            unawaited(_flushWebViewDiagnostics());
            unawaited(_verifyWebViewDocument());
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
      _aprsBWriteTimer?.cancel();
      _aprsBWriteTimer = null;
      _pendingAprsBChannelId = null;
      _pendingAprsBFrequencyHz = null;
      _aprsBWriteAcknowledged = false;
      _followTimer?.cancel();
      _followTimer = null;
      if (_followActiveVfo != null &&
          (_manualVfoIndex == 1 || _manualVfoIndex == 2) &&
          oldWidget.deviceId > 0) {
        _broker.dispatch(
          deviceId: oldWidget.deviceId,
          name: 'SwitchVfo',
          data: _manualVfoIndex,
          store: false,
        );
      }
      _followActiveVfo = null;
      _manualVfoIndex = null;
      _aprsModeAutoCheckedDeviceId = null;
      _aprsModeExpectedBIndex = null;
      _suppressFollowUntilRxEnds = false;
      // Radio GPS belongs to the previously selected device; do not leave its
      // coordinates visible after switching radios or entering no-radio mode.
      _radioGps = null;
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

  Future<void> _flushWebViewDiagnostics() async {
    try {
      await _controller?.runJavaScript(
        'window.__veroFlushDiagnostics && window.__veroFlushDiagnostics();',
      );
    } catch (e) {
      // Keep the document verification path as the primary load diagnostic;
      // a missing flush hook must not itself prevent the Plus UI from loading.
      _broker.logInfo('[Plus WebView] Diagnostic queue flush unavailable: $e');
    }
  }

  Future<void> _verifyWebViewDocument() async {
    try {
      final result = await _controller?.runJavaScriptReturningResult(
        "JSON.stringify({ready:document.readyState,"
        "title:document.title,"
        "pages:document.querySelectorAll('main .page').length,"
        "active:document.querySelectorAll('main .page.active').length,"
        "bodyHeight:document.body?document.body.scrollHeight:0})",
      );
      if (!mounted || result == null) return;
      final diagnostic = result.toString();
      if (diagnostic.contains('"pages":0') ||
          diagnostic.contains('"active":0') ||
          diagnostic.contains('"bodyHeight":0')) {
        setState(() {
          _error = 'The Plus page loaded, but its screen content is missing. '
              'WebView diagnostic: $diagnostic';
        });
      } else {
        _broker.logInfo('[Plus WebView] Document mounted: $diagnostic');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not verify the Plus screen: $e');
      }
    }
  }

  void _subscribe() {
    // The address book belongs to device 0 and remains available even when no
    // radio is connected. Plus launches the existing APRS conversation flow.
    _broker.subscribe(
      deviceId: 0,
      name: 'PlusWxBotAuto',
      callback: (_, __, data) => _configureWxBotAuto(data),
    );
    _configureWxBotAuto(_broker.getValueDynamic(0, 'PlusWxBotAuto'));
    _broker.subscribe(
      deviceId: 1,
      name: 'AprsSendError',
      callback: _onAprsSendError,
    );
    _broker.subscribe(
      deviceId: 1,
      name: 'WxBotPendingUntil',
      callback: (_, __, data) => _applyWxBotPendingUntil(data),
    );
    _applyWxBotPendingUntil(_broker.getValueDynamic(1, 'WxBotPendingUntil'));
    _broker.subscribe(
      deviceId: 0,
      name: 'Stations',
      callback: (_, __, ___) => _publishState(),
    );
    _broker.subscribe(
      deviceId: 0,
      name: 'AprsDefaultFrequencyHz',
      callback: (_, __, ___) => _publishState(),
    );
    // Radio-specific subscriptions are optional. The APRS packet store,
    // APRS-IS activity, address book, and GPS feed are global services and
    // must remain live even when Plus is opened without a connected radio.
    if (widget.deviceId > 0) {
      _broker.subscribeMultiple(
        deviceId: widget.deviceId,
        names: ['State', 'Settings', 'HtStatus', 'Channels', 'VfoChannels', 'FreqModeFreq', 'FreqModeActive', 'BatteryAsPercentage', 'Volume', 'Mute', 'Info', 'ChannelWriteResult', 'AudioState'],
        callback: (_, name, data) {
          if (name == 'State' && data == 'Connected') _requestRadioVolume();
          if (name == 'State' && data != 'Connected') {
            _aprsModeAutoCheckedDeviceId = null;
            _aprsModeExpectedBIndex = null;
            _aprsBWriteTimer?.cancel();
            _aprsBWriteTimer = null;
            _pendingAprsBChannelId = null;
            _pendingAprsBFrequencyHz = null;
            _aprsBWriteAcknowledged = false;
          }
          if (name == 'ChannelWriteResult') _handleChannelWriteResult(data);
          if (name == 'Channels') _confirmAprsBReadback();
          if (name == 'Settings' || name == 'Channels' || name == 'State') {
            _maybeAutoEnableAprsB();
            if (name == 'Settings') _observeAprsBModeAssignment();
          }
          _publishState();
        },
      );
      if (_broker.getValue<String>(widget.deviceId, 'State', '') == 'Connected') {
        _requestRadioVolume();
        _maybeAutoEnableAprsB();
      }
      _broker.subscribe(
        deviceId: widget.deviceId,
        name: 'Position',
        callback: (_, __, data) {
          final position = data is RadioPosition
              ? data
              : data is Map
                  ? RadioPosition.fromJson(Map<String, dynamic>.from(data))
                  : null;
          if (position != null &&
              (position.locked || position.latitude != 0 || position.longitude != 0)) {
            _radioGps = position;
          } else {
            _radioGps = null;
          }
          _publishState();
        },
      );
      _radioGps = _broker.getValue<RadioPosition>(widget.deviceId, 'Position', null);
    }

    // Application audio volume is global, not tied to a connected radio.
    _broker.subscribe(
      deviceId: 0,
      name: 'OutputVolume',
      callback: (_, __, ___) => _publishState(),
    ); 
    _broker.subscribe(
      deviceId: 0,
      name: 'MicrophoneGain',
      callback: (_, __, ___) => _publishState(),
    );
    _broker.subscribe(
      deviceId: 1,
      name: 'ModernPttStatus',
      callback: (_, __, ___) => _publishState(),
    );

    _broker.subscribe(deviceId: 1, name: 'AprsFrame', callback: _onAprsFrame);
    _broker.subscribe(deviceId: 1, name: 'AprsPacketList', callback: _onAprsPacketList);
    // APRS-IS history is a separate packet stream. Include it in the Plus
    // station preview too, while preserving the per-station newest-report guard.
    _broker.subscribe(deviceId: 1, name: 'AprsIsPacketList', callback: _onAprsPacketList);
    _broker.subscribe(
      deviceId: 1,
      name: 'GpsData',
      callback: (_, __, data) {
        final gps = data is GpsData
            ? data
            : data is Map
                ? GpsData.fromJson(Map<String, dynamic>.from(data))
                : null;
        _serialGps = gps != null && gps.isFixed ? gps : null;
        _publishState();
      },
    );
    _serialGps = _broker.getValue<GpsData>(1, 'GpsData', null);
    if (_serialGps?.isFixed != true) _serialGps = null;
    _broker.subscribe(
      deviceId: 1,
      name: 'PlusAprsSnapshot',
      callback: (_, __, data) {
        if (data is! Map) return;
        _aprsHomeSnapshot = Map<String, Object?>.from(data);
        _publishState();
      },
    );
    _aprsHomeSnapshot = Map<String, Object?>.from(
      _broker.getValueDynamic(1, 'PlusAprsSnapshot') is Map
          ? _broker.getValueDynamic(1, 'PlusAprsSnapshot') as Map
          : const <String, Object?>{},
    );
    // Request cached APRS packets so the Home weather snapshot can populate
    // from reports already received before Plus was opened. Request again when
    // the packet store announces readiness in case the first request was early.
    _broker.subscribe(
      deviceId: 1,
      name: 'AprsStoreReady',
      callback: (_, __, ___) => _requestWeatherHistory(),
    );
    _requestWeatherHistory();
    _broker.subscribe(
      deviceId: 1,
      name: 'ConnectedRadios',
      callback: (_, __, ___) => _publishState(),
    );
  }


  /// Keeps automatic WXBOT requests alive while Plus Home is the active UI.
  /// The APRS tab has its own equivalent scheduler while Classic is active;
  /// both use the same SendAprsMessage transport and RF-only policy.
  void _configureWxBotAuto(Object? value) {
    final config = value is Map ? value : const <String, Object?>{};
    final enabled = config['enabled'] == true;
    final interval = normalizeWxBotAutoInterval(config['intervalMinutes']);
    _wxBotAutoTimer?.cancel();
    _wxBotAutoTimer = null;
    _wxBotAutoEnabled = enabled;
    if (!enabled) return;
    // First request is intentionally delayed; enabling the feature never
    // causes an immediate unattended RF transmission.
    _wxBotAutoTimer = Timer.periodic(Duration(minutes: interval), (_) {
      _sendAutomaticWxBotRequest();
    });
  }

  void _setWxBotRequestPending(bool pending, {String? requestId}) {
    _wxBotPendingRequestId = pending ? requestId : null;
    final until = pending
        ? DateTime.now().add(const Duration(minutes: 5)).millisecondsSinceEpoch
        : 0;
    _broker.dispatch(
      deviceId: 1,
      name: 'WxBotPendingUntil',
      data: until,
      store: true,
    );
    _applyWxBotPendingUntil(until);
  }

  void _onAprsSendError(int deviceId, String name, Object? data) {
    if (data is! Map || data['requestId'] != _wxBotPendingRequestId) return;
    _setWxBotRequestPending(false);
  }

  void _applyWxBotPendingUntil(Object? value) {
    final until = value is num && value.isFinite ? value.toInt() : 0;
    final remainingMs = until - DateTime.now().millisecondsSinceEpoch;
    _wxBotPendingTimer?.cancel();
    _wxBotPendingTimer = null;
    _wxBotRequestPending = remainingMs > 0;
    if (!_wxBotRequestPending) _wxBotPendingRequestId = null;
    if (_wxBotRequestPending) {
      _wxBotPendingTimer = Timer(Duration(milliseconds: remainingMs), () {
        _setWxBotRequestPending(false);
      });
    }
    _publishState();
  }

  void _sendAutomaticWxBotRequest() {
    if (!_wxBotAutoEnabled || _wxBotRequestPending || !mounted) return;
    final location = (_broker.getValue<String>(0, 'WxBotLocation', '') ?? '').trim();
    if (location.isEmpty ||
        !transmitPermissionEnabled(
          _broker.getValueDynamic(0, 'AllowTransmit', 0),
        )) return;
    final request = buildWxBotRequestMessage(
      location: location,
      timeIndex: _broker.getValue<int>(0, 'WxBotTime', 0) ?? 0,
      reportIndex: _broker.getValue<int>(0, 'WxBotReport', 0) ?? 0,
    );
    if (request == null) return;

    // Use a connected radio with an actual APRS memory. Never fall back to
    // APRS-IS for unattended requests and never transmit while another app
    // workflow owns the radio.
    // Plus is a one-radio experience: use only the radio selected for this
    // Plus screen. If it has no APRS channel or is disconnected/locked, skip
    // the request rather than silently routing through another connected radio.
    final selectedRadio = widget.deviceId;
    if (selectedRadio <= 0 ||
        (_broker.getValue<String>(selectedRadio, 'State', '') ?? '') != 'Connected') {
      return;
    }
    final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
      selectedRadio, 'Channels', radio.RadioChannelInfo.fromJson,
    ) ?? const <radio.RadioChannelInfo>[];
    if (selectedPlusWxBotRadioDeviceId(
      selectedRadioDeviceId: selectedRadio,
      selectedRadioConnected: true,
      selectedRadioHasAprsChannel: channels.any(
        (channel) => channel.name.trim().toUpperCase() == 'APRS',
      ),
    ) == null) return;
    final rawLock = _broker.getValueDynamic(selectedRadio, 'LockState');
    final lock = rawLock is Map
        ? RadioLockState.fromJson(Map<String, dynamic>.from(rawLock))
        : null;
    if (lock?.isLocked == true &&
        lock?.usage != 'Digipeater' &&
        lock?.usage != 'APRSSat') return;

    final requestId = '${DateTime.now().microsecondsSinceEpoch}-$selectedRadio';
    _setWxBotRequestPending(true, requestId: requestId);
    _broker.dispatch(
      deviceId: 1,
      name: 'SendAprsMessage',
      data: AprsSendMessageData(
        destination: 'WXBOT',
        message: request,
        radioDeviceId: selectedRadio,
        route: wxBotRouteFromSettings(
          _broker.getValue<String>(0, 'AprsRoutes', '') ?? '',
          _broker.getValue<int>(0, 'SelectedAprsRoute', 0) ?? 0,
        ),
        policy: AprsLinkPolicy.rfOnly,
        requestId: requestId,
      ),
      store: false,
    );
  }

  void _requestRadioVolume() {
    if (widget.deviceId <= 0) return;
    _broker.dispatch(
      deviceId: widget.deviceId,
      name: 'GetVolume',
      data: null,
      store: false,
    );
  }

  void _requestWeatherHistory() {
    _broker.dispatch(
      deviceId: 1,
      name: 'RequestAprsPackets',
      data: null,
      store: false,
    );
  }

  void _onAprsPacketList(int deviceId, String name, Object? data) {
    if (data is! List) return;
    for (final item in data) {
      if (item is AprsPacket) {
        _recordWeatherPacket(item);
        _recordHomeStation(item);
      }
    }
    _publishState();
  }

  void _onAprsFrame(int deviceId, String name, Object? data) {
    if (data is! AprsFrameEventArgs) return;
    final packet = data.aprsPacket;
    final callsign = _broker.getValue<String>(0, 'CallSign', '')?.trim() ?? '';
    if (packet.dataType == PacketDataType.message &&
        isMatchingWxBotRfReply(
          incoming: data.ax25Packet.incoming,
          fromAprsIs: packet.fromAprsIs,
          source: packet.sourceCallsignWithId,
          addressee: packet.messageData.addressee,
          localCallsign: callsign,
        )) {
      _setWxBotRequestPending(false);
    }
    _recordWeatherPacket(packet);
    _recordHomeStation(data.aprsPacket);
    _publishState();
  }

  void _recordWeatherPacket(AprsPacket packet) {
    final weather = packet.weather;
    if (weather == null || !weather.hasData || packet.packet == null) return;
    final station = packet.sourceCallsignWithId.trim();
    if (station.isEmpty) return;
    final position = packet.position.coordinateSet;
    final reportTime = packet.packet!.time;
    final previousTime = DateTime.tryParse(
      _weatherReports[station]?['time'] as String? ?? '',
    );
    // Cached APRS history is not guaranteed to arrive oldest-first. Never let
    // an older packet replace a station's newer weather observation.
    if (previousTime != null && reportTime.isBefore(previousTime)) return;
    _weatherReports[station] = {
      'station': station,
      'report': weather.toReadableString(),
      'time': reportTime.toIso8601String(),
      'latitude': position.latitude.value,
      'longitude': position.longitude.value,
      'source': packet.fromAprsIs ? 'APRS-IS' : 'RF',
    };
    if (_weatherReports.length > 100) {
      final oldest = _weatherReports.entries.toList()
        ..sort((x, y) => (DateTime.tryParse(x.value['time'] as String? ?? '') ?? DateTime(1970))
            .compareTo(DateTime.tryParse(y.value['time'] as String? ?? '') ?? DateTime(1970)));
      _weatherReports.remove(oldest.first.key);
    }
  }

  void _recordHomeStation(AprsPacket packet) {
    if (packet.packet == null || !packet.position.isValid()) return;
    final lat = packet.position.coordinateSet.latitude.value;
    final lng = packet.position.coordinateSet.longitude.value;
    if (!lat.isFinite || !lng.isFinite ||
        lat < -90 || lat > 90 || lng < -180 || lng > 180 ||
        (lat == 0 && lng == 0)) return;
    final callsign = packet.sourceCallsignWithId.trim();
    if (callsign.isEmpty) return;
    final reportTime = packet.timeStamp ?? packet.packet!.time;
    final previousTime = DateTime.tryParse(
      _homeStations[callsign]?['time'] as String? ?? '',
    );
    // A late historical position must not move a station back in time.
    if (previousTime != null && reportTime.isBefore(previousTime)) return;
    _homeStations[callsign] = {
      'station': callsign,
      'latitude': lat,
      'longitude': lng,
      'time': reportTime.toIso8601String(),
      'source': packet.fromAprsIs ? 'APRS-IS' : 'RF',
      'symbol': packet.symbol,
      'symbolTable': packet.symbolTable,
    };
    if (_homeStations.length > 50) {
      final oldest = _homeStations.entries.toList()
        ..sort((a, b) => (DateTime.tryParse(a.value['time'] as String? ?? '') ?? DateTime(1970))
            .compareTo(DateTime.tryParse(b.value['time'] as String? ?? '') ?? DateTime(1970)));
      _homeStations.remove(oldest.first.key);
    }
  }

  Map<String, Object?> _homeLocationSnapshot() {
    final gps = _serialGps;
    if (gps != null && gps.isFixed) {
      return {
        'fixed': true, 'source': 'External GPS',
        'latitude': gps.latitude, 'longitude': gps.longitude,
        'altitude': gps.altitude, 'satellites': gps.satellites,
        'time': gps.gpsTime.toIso8601String(),
      };
    }
    final radioPosition = _radioGps;
    if (radioPosition != null &&
        (radioPosition.locked || radioPosition.latitude != 0 || radioPosition.longitude != 0)) {
      return {
        // Coordinates can remain cached after GPS lock is lost. Keep them
        // available for display, but only call them a current fix when the
        // radio explicitly reports a lock.
        'fixed': radioPosition.locked, 'source': 'Radio GPS',
        'latitude': radioPosition.latitude, 'longitude': radioPosition.longitude,
        'altitude': radioPosition.altitude, 'satellites': null,
        'time': radioPosition.timestamp?.toIso8601String(),
      };
    }
    return {'fixed': false, 'source': 'No GPS fix'};
  }

  List<Map<String, String>> _aprsContactsSnapshot() {
    final raw = _broker.getValueDynamic(0, 'Stations', null);
    if (raw is! List) return const [];
    final contacts = <Map<String, String>>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final type = item['StationType'] ?? item['stationType'];
      final typeName = '$type'.toLowerCase();
      final typeIndex = type is num ? type.toInt() : int.tryParse(typeName);
      if (typeIndex != 1 && typeName != 'aprs') continue;
      final callsign = (item['Callsign'] ?? item['callsign'] ?? '').toString().trim();
      if (callsign.isEmpty) continue;
      final name = (item['Name'] ?? item['name'] ?? '').toString().trim();
      contacts.add({'callsign': callsign, 'name': name});
    }
    contacts.sort((a, b) {
      final aName = a['name']!.isEmpty ? a['callsign']! : a['name']!;
      final bName = b['name']!.isEmpty ? b['callsign']! : b['name']!;
      return aName.toLowerCase().compareTo(bName.toLowerCase());
    });
    return contacts;
  }

  Map<String, Object?> _stateSnapshot() {
    if (widget.deviceId <= 0) {
      return {
        'connected': false,
        'radioMode': 'Not connected',
        'fmRadioSupported': false,
        'noaaSupported': false,
        'noaaChannel': null,
        'weatherMode': 0,
        'noaaActive': false,
        'pttAvailable': false,
        'freqA': null,
        'freqB': null,
        'txFreqA': null,
        'txFreqB': null,
        'channelAInfo': null,
        'channelBInfo': null,
        'channelAIsMemory': false,
        'channelBIsMemory': false,
        'selected': 'A',
        'dualWatch': false,
        'scanning': false,
        'squelchLevel': 0,
        'supportsMediumPower': false,
        'showVrn7500Wattage': false,
        'talkAroundA': false,
        'talkAroundB': false,
        'talkAroundAvailableA': false,
        'talkAroundAvailableB': false,
        'channels': <Object?>[],
        'transmitting': false,
        'weatherReports': <Object?>[],
        'aprsSnapshot': <String, Object?>{..._aprsHomeSnapshot, 'wxBotPending': _wxBotRequestPending},
        'aprsContacts': _aprsContactsSnapshot(),
        'homeStations': _homeStations.values.toList(),
        'homeLocation': _homeLocationSnapshot(),
        'batteryPercent': null,
        'signalLevel': null,
        'radioVolume': null,
        'audioEnabled': false,
        'appVolume': _broker.getValue<num>(0, 'OutputVolume', 1.0)?.toDouble() ?? 1.0,
        'appMuted': false,
        'micGain': _broker.getValue<num>(0, 'MicrophoneGain', 1.0)?.toDouble() ?? 1.0,
        'microphoneSupported': MicrophoneCapture.isSupported,
        'pttStatus': const {'available': false, 'active': false, 'draining': false, 'reason': 'Connect a radio first.'},
        'audioChannelSupported': _supportsAppAudioChannel,
      };
    }
    final state = _broker.getValue<String>(widget.deviceId, 'State', 'Disconnected') ?? 'Disconnected';
    final rawInfo = _broker.getValueDynamic(widget.deviceId, 'Info');
    final supportsMediumPower = supportsVeroMediumPower(rawInfo);
    final showVrn7500Wattage = hasVeroN7500PowerRatings(rawInfo);
    final pttStatus = _modernPttStatusSnapshot();
    final settings = _broker.getJsonValue<RadioSettings>(
      widget.deviceId, 'Settings', RadioSettings.fromJson,
    );
    final status = _broker.getJsonValue<RadioHtStatus>(
      widget.deviceId, 'HtStatus', RadioHtStatus.fromJson,
    );
    _handleReceiveFollow(settings, status);
    final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
      widget.deviceId, 'Channels', radio.RadioChannelInfo.fromJson,
    ) ?? const <radio.RadioChannelInfo>[];
    final rawVfoChannels = _broker.getJsonListValue<radio.RadioChannelInfo>(
      widget.deviceId, 'VfoChannels', radio.RadioChannelInfo.fromJson,
    ) ?? const <radio.RadioChannelInfo>[];
    final vfoChannels = {
      for (final channel in rawVfoChannels) channel.channelId: channel,
    };
    radio.RadioChannelInfo? channel(int index) {
      if (index < 0 || index >= channels.length) return null;
      return channels[index];
    }
    bool isVfoSlot(int index) =>
        vfoChannels.containsKey(index) ||
        radio.isVfoChannelId(index, channels.length);

    final channelAIndex = settings?.channelA ?? -1;
    final channelBIndex = settings?.channelB ?? -1;
    final aIsMemoryChannel = !isVfoSlot(channelAIndex) &&
        channelAIndex >= 0 && channelAIndex < channels.length;
    final bIsMemoryChannel = !isVfoSlot(channelBIndex) &&
        channelBIndex >= 0 && channelBIndex < channels.length;
    final a = settings == null
        ? null
        : (isVfoSlot(channelAIndex)
            ? vfoChannels[channelAIndex]
            : channel(channelAIndex));
    final b = settings == null
        ? null
        : (isVfoSlot(channelBIndex)
            ? vfoChannels[channelBIndex]
            : channel(channelBIndex));
    final freqModeActive = _broker.getValue<bool>(widget.deviceId, 'FreqModeActive', false) ?? false;
    final freqModeHz = _broker.getValue<int>(widget.deviceId, 'FreqModeFreq', 0) ?? 0;

    // VFO frequency settings are persistent keypad-slot values, not the
    // current frequency of an ordinary memory channel. Mirror Classic: use
    // them only when the selected channel slot is a VFO slot.
    var freqAHz = isVfoSlot(channelAIndex)
        ? (a?.rxFreq ?? (settings?.vfo1FreqHz ?? 0))
        : a?.rxFreq;
    var freqBHz = isVfoSlot(channelBIndex)
        ? (b?.rxFreq ?? (settings?.vfo2FreqHz ?? 0))
        : b?.rxFreq;

    // Frequency mode reports the live tuned frequency for the VFO selected
    // by the radio firmware; never overwrite an ordinary memory-channel label.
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
      'radioMode': settings == null
          ? 'Reading radio…'
          : (freqModeActive ||
                  isVfoSlot(channelAIndex) ||
                  isVfoSlot(channelBIndex)
              ? 'VFO mode'
              : 'Memory mode'),
      'fmRadioSupported': state == 'Connected' && (_broker.getValueDynamic(widget.deviceId, 'Info') is Map && (_broker.getValueDynamic(widget.deviceId, 'Info') as Map)['supportRadio'] == true),
      'noaaSupported': state == 'Connected' && (_broker.getValueDynamic(widget.deviceId, 'Info') is Map && (_broker.getValueDynamic(widget.deviceId, 'Info') as Map)['supportNoaa'] == true),
      'noaaChannel': settings?.noaaCh,
      'weatherMode': settings?.wxMode ?? 0,
      // NOAA is a live tuner state, not inferred from the persisted wxMode preference.
      'noaaActive': settings?.channelA == 254 && (status?.currChId ?? 0) >= 254,
      // PTT readiness is owned by the shared Comms controller below.
      'freqA': freqAHz == null || freqAHz <= 0 ? null : freqAHz / 1000000,
      'freqB': freqBHz == null || freqBHz <= 0 ? null : freqBHz / 1000000,
      'txFreqA': a == null || a.txFreq <= 0 ? null : a.txFreq / 1000000,
      'txFreqB': b == null || b.txFreq <= 0 ? null : b.txFreq / 1000000,
      // Full per-VFO channel data powers the Plus radio readout. Editing is
      // delegated to the existing native channel editor for memory channels.
      'channelAInfo': a?.toJson(),
      'channelBInfo': b?.toJson(),
      'channelAIsMemory': aIsMemoryChannel,
      'channelBIsMemory': bIsMemoryChannel,
      // The APRS radar treatment is enabled only when the actual B memory slot
      // is named APRS; a saved preference or frequency alone is not proof.
      'aprsOnB': b?.name == 'APRS',
      'aprsModeAvailable': state == 'Connected' && settings != null && channels.isNotEmpty,
      'aprsDefaultFrequency': (_broker.getValue<int>(
        0, 'AprsDefaultFrequencyHz', null,
      ) ?? (regionalAprsDefaultFrequencyMhz() * 1000000).round()) / 1000000,
      'selected': selected,
      'dualWatch': settings?.doubleChannel != null && settings!.doubleChannel != 0,
      'scanning': settings?.scan ?? false,
      'squelchLevel': settings?.squelchLevel ?? 0,
      'supportsMediumPower': supportsMediumPower,
      'showVrn7500Wattage': showVrn7500Wattage,
      // Power is stored on each memory or keypad-VFO channel record:
      // max=High, med=Medium, neither=Low.
      'powerA': a == null ? null : (a.txAtMaxPower ? 2 : (a.txAtMedPower ? 1 : 0)),
      'powerB': b == null ? null : (b.txAtMaxPower ? 2 : (b.txAtMedPower ? 1 : 0)),
      'powerFixedA': a?.fixedTxPower ?? false,
      'powerFixedB': b?.fixedTxPower ?? false,
      'talkAroundA': a?.talkAround ?? false,
      'talkAroundB': b?.talkAround ?? false,
      'talkAroundAvailableA': isVeroTalkAroundAvailable(
        isMemoryChannel: aIsMemoryChannel,
        channelName: a?.name ?? '',
      ),
      'talkAroundAvailableB': isVeroTalkAroundAvailable(
        isMemoryChannel: bIsMemoryChannel,
        channelName: b?.name ?? '',
      ),
      'channels': channels.map((c) => c.toJson()).toList(),
      'transmitting': status?.isInTx ?? false,
      'rxVfo': rxVfo,
      'weatherReports': _weatherReports.values.toList(),
      'aprsSnapshot': <String, Object?>{..._aprsHomeSnapshot, 'wxBotPending': _wxBotRequestPending},
      'aprsContacts': _aprsContactsSnapshot(),
      'homeStations': _homeStations.values.toList(),
      'homeLocation': _homeLocationSnapshot(),
      'batteryPercent': _broker.getValue<int>(widget.deviceId, 'BatteryAsPercentage', null),
      'signalLevel': status?.rssi,
      'radioVolume': _broker.getValue<int>(widget.deviceId, 'Volume', null),
      'audioEnabled': _broker.getValue<bool>(widget.deviceId, 'AudioState', false) ?? false,
      'appVolume': _broker.getValue<num>(0, 'OutputVolume', 1.0)?.toDouble() ?? 1.0,
      'appMuted': _broker.getValue<bool>(widget.deviceId, 'Mute', false) ?? false,
      'micGain': _broker.getValue<num>(0, 'MicrophoneGain', 1.0)?.toDouble() ?? 1.0,
      'microphoneSupported': MicrophoneCapture.isSupported,
      'pttStatus': pttStatus,
      'pttAvailable': pttStatus['available'] == true,
      'audioChannelSupported': _supportsAppAudioChannel,
    };
  }

  Map<String, Object?> _modernPttStatusSnapshot() {
    final value = _broker.getValueDynamic(1, 'ModernPttStatus');
    if (value is Map) {
      final status = Map<String, Object?>.from(value);
      final statusRadioId = status['radioDeviceId'];
      if (widget.deviceId > 0 &&
          statusRadioId is int &&
          statusRadioId != widget.deviceId) {
        return <String, Object?>{
          ...status,
          'available': false,
          'active': false,
          'reason': 'Select this radio as the active HTCommander radio before using PTT.',
        };
      }
      return status;
    }
    return const <String, Object?>{
      'available': false,
      'active': false,
      'draining': false,
      'reason': 'PTT controller is initializing.',
    };
  }

  bool _isReceiving(RadioSettings? settings, RadioHtStatus? status) {
    return settings != null &&
        status != null &&
        settings.doubleChannel != 0 &&
        !settings.scan &&
        !status.isScan &&
        status.isPowerOn &&
        !status.isInTx &&
        status.isInRx &&
        status.isSq;
  }

  void _handleReceiveFollow(RadioSettings? settings, RadioHtStatus? status) {
    if (status == null || settings == null) return;
    final receiving = _isReceiving(settings, status);

    if (_manualVfoIndex == null) {
      final selected = status.doubleChannel.index;
      _manualVfoIndex = selected == 2 ? 2 : 1;
    }

    // A manual A/B tap during reception wins until that reception ends.
    if (_suppressFollowUntilRxEnds) {
      if (!receiving) _suppressFollowUntilRxEnds = false;
      return;
    }

    if (!_followEnabled) {
      if (_followActiveVfo != null) _scheduleFollowRestore();
      return;
    }

    if (receiving) {
      final receivingVfo = status.displayedVfo(settings);
      final receivingChannelId = receivingVfo == 1
          ? settings.channelA
          : receivingVfo == 2
          ? settings.channelB
          : -1;
      final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
        widget.deviceId,
        'Channels',
        radio.RadioChannelInfo.fromJson,
      ) ?? const <radio.RadioChannelInfo>[];
      final receivingChannelIsAprs = channels.any(
        (channel) =>
            channel.channelId == receivingChannelId && channel.name == 'APRS',
      );
      if (!shouldFollowReceivedVfo(
        receivingVfo: receivingVfo,
        receivingChannelIsAprs: receivingChannelIsAprs,
      )) {
        if (_followActiveVfo != null) _scheduleFollowRestore();
        return;
      }

      _followTimer?.cancel();
      _followTimer = null;
      if (_followActiveVfo != receivingVfo) {
        _followActiveVfo = receivingVfo;
        if (status.doubleChannel.index != receivingVfo) {
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: 'SwitchVfo',
            data: receivingVfo,
            store: false,
          );
        }
      }
    } else if (_followActiveVfo != null) {
      _scheduleFollowRestore();
    }
  }

  void _scheduleFollowRestore() {
    if (_followTimer != null) return;
    _followTimer = Timer(Duration(milliseconds: _followHoldMs), () {
      _followTimer = null;
      if (!mounted || !_followEnabled || _suppressFollowUntilRxEnds) return;
      final target = _manualVfoIndex;
      _followActiveVfo = null;
      if (target == 1 || target == 2) {
        _broker.dispatch(
          deviceId: widget.deviceId,
          name: 'SwitchVfo',
          data: target,
          store: false,
        );
      }
    });
  }

  void _setManualVfo(int vfo) {
    _manualVfoIndex = vfo;
    _followTimer?.cancel();
    _followTimer = null;
    _followActiveVfo = null;
    final settings = _broker.getJsonValue<RadioSettings>(
      widget.deviceId, 'Settings', RadioSettings.fromJson,
    );
    final status = _broker.getJsonValue<RadioHtStatus>(
      widget.deviceId, 'HtStatus', RadioHtStatus.fromJson,
    );
    _suppressFollowUntilRxEnds = _isReceiving(settings, status);
  }

  void _setFollow(bool enabled, int holdMs) {
    _followEnabled = enabled;
    _followHoldMs = holdMs.clamp(250, 10000).toInt();
    if (!enabled) {
      _followTimer?.cancel();
      _followTimer = null;
      if (_followActiveVfo != null) {
        final target = _manualVfoIndex;
        if (target == 1 || target == 2) {
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: 'SwitchVfo',
            data: target,
            store: false,
          );
        }
      }
      _followActiveVfo = null;
      _suppressFollowUntilRxEnds = false;
    } else {
      final settings = _broker.getJsonValue<RadioSettings>(
        widget.deviceId, 'Settings', RadioSettings.fromJson,
      );
      final status = _broker.getJsonValue<RadioHtStatus>(
        widget.deviceId, 'HtStatus', RadioHtStatus.fromJson,
      );
      _handleReceiveFollow(settings, status);
    }
  }

  Future<void> _publishState() async {
    if (!_pageReady || !mounted) return;
    final encoded = jsonEncode(_stateSnapshot());
    await _controller?.runJavaScript('window.veroApplyNativeState($encoded);');
  }

  /// Writes selected fields through the radio's existing raw settings model.
  /// toByteArrayWith preserves every setting not explicitly changed here.
  bool _writeRadioSettings({
    bool? scan,
    int? dualChannel,
    int? squelchLevel,
    int? channelA,
    int? channelB,
  }) {
    final settings = _bluetooth.radioInstance(widget.deviceId)?.settings;
    if (settings == null) {
      _showMessage('Radio settings are not available yet. Try again when connected.');
      return false;
    }
    try {
      final bytes = settings.toByteArrayWith(
        scan: scan,
        doubleChannel: dualChannel,
        squelchLevel: squelchLevel,
        channelA: channelA,
        channelB: channelB,
      );
      _broker.dispatch(
        deviceId: widget.deviceId,
        name: 'WriteSettings',
        data: bytes,
        store: false,
      );
      return true;
    } catch (error) {
      _showMessage('Radio settings could not be prepared or sent: $error');
      return false;
    }
  }
  Map<String, Object?> _aprsModeRecords() {
    final raw = _broker.getValueDynamic(0, 'PlusAprsBModeByRadio');
    if (raw is! Map) return <String, Object?>{};
    return Map<String, Object?>.from(raw);
  }

  String? _aprsModeRadioKey() {
    if (widget.deviceId <= 0) return null;
    final mac = (_broker.getValue<String>(widget.deviceId, 'MacAddress', '') ?? '')
        .trim().toUpperCase();
    return mac.isEmpty ? null : mac;
  }

  void _saveAprsModeRecord(String radioKey, Map<String, Object?> record) {
    final records = _aprsModeRecords();
    records[radioKey] = record;
    _broker.dispatch(
      deviceId: 0,
      name: 'PlusAprsBModeByRadio',
      data: records,
      store: true,
    );
  }

  void _maybeAutoEnableAprsB() {
    if (widget.deviceId <= 0 ||
        _aprsModeAutoCheckedDeviceId == widget.deviceId ||
        _broker.getValue<String>(widget.deviceId, 'State', '') != 'Connected') {
      return;
    }
    final settings = _broker.getJsonValue<RadioSettings>(
      widget.deviceId, 'Settings', RadioSettings.fromJson,
    );
    final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
      widget.deviceId, 'Channels', radio.RadioChannelInfo.fromJson,
    );
    if (settings == null || channels == null || channels.isEmpty) return;
    // Do not interpret a stale/out-of-range B index as a user override while
    // the radio is still supplying its initial settings readback.
    if (!isAprsBModeReadbackReady(
      channelsAvailable: true,
      channelCount: channels.length,
      channelBIndex: settings.channelB,
    )) return;
    final radioKey = _aprsModeRadioKey();
    if (radioKey == null) return;
    final saved = _aprsModeRecords()[radioKey];
    if (saved is Map && saved['enabled'] == false) {
      _aprsModeAutoCheckedDeviceId = widget.deviceId;
      return;
    }
    final a = settings.channelA >= 0 && settings.channelA < channels.length
        ? channels[settings.channelA]
        : null;
    final b = settings.channelB >= 0 && settings.channelB < channels.length
        ? channels[settings.channelB]
        : null;
    if (saved is Map && saved['enabled'] == true &&
        saved['aprsChannelId'] is num &&
        b?.channelId != (saved['aprsChannelId'] as num).toInt()) {
      final previousIndex = (saved['previousBIndex'] as num?)?.toInt();
      if (previousIndex == null || settings.channelB != previousIndex) {
        // The user changed B since the last Plus session. Respect that choice
        // instead of silently moving B back to APRS on reconnect.
        _saveAprsModeRecord(radioKey, {'enabled': false});
        _aprsModeAutoCheckedDeviceId = widget.deviceId;
        return;
      }
    }
    if (a?.name.trim().toUpperCase() == 'APRS') {
      _aprsModeAutoCheckedDeviceId = widget.deviceId;
      return;
    }
    if (b?.name.trim().toUpperCase() == 'APRS') {
      _aprsModeAutoCheckedDeviceId = widget.deviceId;
      if (saved is! Map || saved['enabled'] != true) {
        _saveAprsModeRecord(radioKey, {
          'enabled': true,
          'aprsChannelId': b!.channelId,
        });
      }
      return;
    }
    final aprsIndex = findAprsMemoryIndex(
      channels, excludedChannelId: a?.channelId,
    );
    // If no APRS memory exists, leave the user's channels untouched. The
    // explicit toggle opens Classic APRS setup rather than overwriting a slot.
    if (aprsIndex == null) return;
    _aprsModeAutoCheckedDeviceId = widget.deviceId;
    _setAprsBMode(true, automatic: true);
  }

  void _observeAprsBModeAssignment() {
    if (widget.deviceId <= 0 ||
        _broker.getValue<String>(widget.deviceId, 'State', '') != 'Connected') {
      return;
    }
    final radioKey = _aprsModeRadioKey();
    if (radioKey == null) return;
    final saved = _aprsModeRecords()[radioKey];
    if (saved is! Map || saved['enabled'] != true ||
        saved['aprsChannelId'] is! num) return;
    final settings = _broker.getJsonValue<RadioSettings>(
      widget.deviceId, 'Settings', RadioSettings.fromJson,
    );
    if (settings == null) return;
    final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
      widget.deviceId, 'Channels', radio.RadioChannelInfo.fromJson,
    );
    // Settings can arrive before the channel list during connection startup.
    // Treat that as incomplete readback, not evidence that the user replaced B.
    if (!isAprsBModeReadbackReady(
      channelsAvailable: channels != null,
      channelCount: channels?.length ?? 0,
      channelBIndex: settings.channelB,
    )) {
      return;
    }
    final currentB = channels![settings.channelB];
    final aprsId = (saved['aprsChannelId'] as num).toInt();
    if (currentB.channelId == aprsId) {
      _aprsModeExpectedBIndex = null;
      return;
    }
    // While a just-issued enable command is awaiting the radio's Settings
    // readback, B still equals the saved previous index. Do not mistake that
    // intermediate state for a manual override. Outside that pending window,
    // even a return to the old index is an intentional manual B selection.
    final previousIndex = (saved['previousBIndex'] as num?)?.toInt();
    if (isAprsBModeAssignmentPending(
      expectedBIndex: _aprsModeExpectedBIndex,
      previousBIndex: previousIndex,
      currentBIndex: settings.channelB,
    )) return;
    _aprsModeExpectedBIndex = null;
    _saveAprsModeRecord(radioKey, {'enabled': false});
  }

  void _setAprsBMode(bool enabled, {bool automatic = false}) {
    if (widget.deviceId <= 0) return;
    final settings = _broker.getJsonValue<RadioSettings>(
      widget.deviceId, 'Settings', RadioSettings.fromJson,
    );
    final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
      widget.deviceId, 'Channels', radio.RadioChannelInfo.fromJson,
    );
    final radioKey = _aprsModeRadioKey();
    if (settings == null || channels == null || radioKey == null) {
      if (!automatic) _showMessage('Connect to the radio and wait for its channel list before changing APRS mode.');
      return;
    }
    final a = settings.channelA >= 0 && settings.channelA < channels.length
        ? channels[settings.channelA]
        : null;
    final b = settings.channelB >= 0 && settings.channelB < channels.length
        ? channels[settings.channelB]
        : null;
    final saved = _aprsModeRecords()[radioKey];

    if (enabled) {
      if (a?.name.trim().toUpperCase() == 'APRS') {
        if (!automatic) _showMessage('APRS cannot be assigned to A. Load a voice channel into A first.');
        return;
      }
      if (b?.name.trim().toUpperCase() == 'APRS') {
        // APRS may already occupy B before Plus first enables its mode. In
        // that case, normalize the radio to dual-channel mode with voice A
        // selected rather than preserving an off/B/C selection.
        if (needsAprsBVoiceVfoSelection(settings.doubleChannel)) {
          if (!_writeRadioSettings(dualChannel: 1)) return;
        }
        _setManualVfo(1);
        final existingRecord = saved is Map
            ? Map<String, Object?>.from(saved)
            : <String, Object?>{};
        existingRecord['enabled'] = true;
        existingRecord['aprsChannelId'] = b!.channelId;
        _saveAprsModeRecord(radioKey, existingRecord);
        _aprsModeAutoCheckedDeviceId = widget.deviceId;
        return;
      }
      final aprsIndex = findAprsMemoryIndex(
        channels, excludedChannelId: a?.channelId,
      );
      if (aprsIndex == null) {
        if (!automatic) {
          _showMessage('No APRS memory channel exists yet. Opening the Classic APRS tab; use its Configure APRS action to choose a channel slot.');
          _openClassicTab('APRS');
        }
        return;
      }
      final aprsChannel = channels[aprsIndex];
      final previousRecord = saved is Map
          ? Map<String, Object?>.from(saved)
          : null;
      _saveAprsModeRecord(radioKey, {
        'enabled': true,
        'previousBIndex': settings.channelB,
        'previousDualChannel': settings.doubleChannel,
        'aprsChannelId': aprsChannel.channelId,
      });
      // Mark the initial assignment as handled before Settings readback
      // arrives, so the auto-enable observer cannot dispatch a duplicate write.
      _aprsModeAutoCheckedDeviceId = widget.deviceId;
      _aprsModeExpectedBIndex = aprsIndex;
      if (!_writeRadioSettings(channelB: aprsIndex, dualChannel: 1)) {
        _aprsModeAutoCheckedDeviceId = null;
        _aprsModeExpectedBIndex = null;
        _saveAprsModeRecord(
          radioKey,
          previousRecord ?? {'enabled': false},
        );
        return;
      }
      _setManualVfo(1);
      if (!automatic) _showMessage('APRS is now assigned to B. Voice transmission remains on A.');
      return;
    }

    if (saved is! Map || saved['aprsChannelId'] is! num) {
      // APRS may have already been on B before Plus first connected, so no
      // previous assignment is knowable. Fall back to A's voice channel rather
      // than leaving the mode impossible to turn off or guessing old state.
      if (b?.name.trim().toUpperCase() == 'APRS' && settings.channelA >= 0) {
        if (!_writeRadioSettings(
          channelB: settings.channelA,
          dualChannel: 1,
        )) return;
        _setManualVfo(1);
        _saveAprsModeRecord(radioKey, {'enabled': false});
        if (!automatic) _showMessage('APRS mode turned off. B now mirrors A because no previous B channel was saved.');
      } else if (!automatic) {
        _showMessage('No previous B channel was saved. B was left untouched.');
      }
      return;
    }
    final savedAprsId = (saved['aprsChannelId'] as num).toInt();
    if (!canRestoreAprsBBackup(
      currentBChannelId: b?.channelId,
      aprsChannelId: savedAprsId,
    )) {
      _saveAprsModeRecord(radioKey, {'enabled': false});
      if (!automatic) _showMessage('B was changed manually, so its current channel was left untouched.');
      return;
    }
    final previousIndex = (saved['previousBIndex'] as num?)?.toInt();
    final previousDual = (saved['previousDualChannel'] as num?)?.toInt();
    if (previousIndex == null || previousDual == null ||
        previousIndex < 0 || previousIndex > 255) {
      _saveAprsModeRecord(radioKey, {'enabled': false});
      if (!automatic) _showMessage('The previous B assignment could not be restored safely.');
      return;
    }
    if (!_writeRadioSettings(
      channelB: previousIndex,
      dualChannel: previousDual,
    )) return;
    _setManualVfo(1);
    _saveAprsModeRecord(radioKey, {'enabled': false});
    if (!automatic) _showMessage('Previous B channel and dual-watch selection restored.');
  }

  /// Switch back to Classic before dispatching tab-scoped requests. The
  /// Classic tab widgets may be created by the next frame, so sending these
  /// broker events immediately can race their subscriptions when Plus is open.
  void _openClassicTab(
    String tab, {
    int? requestDeviceId,
    String? requestName,
    Object? requestData,
  }) {
    // Switching to Classic replaces this widget, so its own broker client is
    // disposed before the post-frame callback runs. Use a short-lived client
    // owned by this handoff instead; otherwise the tab selection and the
    // one-shot APRS/map request are silently dropped during unmount.
    final handoffBroker = DataBrokerClient();
    widget.onClassic();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      handoffBroker.dispatch(
        deviceId: 0,
        name: 'RequestSelectTab',
        data: tab,
        store: false,
      );
      if (requestDeviceId != null && requestName != null) {
        // Let the selected lazy tab build and subscribe before sending its
        // request. This is important for APRS compose prefill.
        WidgetsBinding.instance.addPostFrameCallback((__) {
          handoffBroker.dispatch(
            deviceId: requestDeviceId,
            name: requestName,
            data: requestData,
            store: false,
          );
          handoffBroker.dispose();
        });
      } else {
        handoffBroker.dispose();
      }
    });
  }

  Future<void> _openRepeaterBook() async {
    final token = (_broker.getValue<String>(0, 'RepeaterBookToken', '') ?? '')
        .trim();
    if (token.isEmpty) {
      _showMessage('Set your RepeaterBook API token in Settings → Comms first.');
      return;
    }

    // Prefer a live GPS fix, then the radio's position, then the configured
    // manual station location. The existing RepeaterBook dialog owns searching,
    // filtering, frequency-capability checks, map display, and staged writes.
    double? lat;
    double? lon;
    if (_serialGps?.isFixed == true) {
      lat = _serialGps!.latitude;
      lon = _serialGps!.longitude;
    } else if (_radioGps != null &&
        (_radioGps!.locked ||
            _radioGps!.latitude != 0 ||
            _radioGps!.longitude != 0)) {
      lat = _radioGps!.latitude;
      lon = _radioGps!.longitude;
    } else {
      final manualLat = _broker.getValue<double>(0, 'ManualLatitude', 0.0) ?? 0.0;
      final manualLon = _broker.getValue<double>(0, 'ManualLongitude', 0.0) ?? 0.0;
      if (manualLat != 0 || manualLon != 0) {
        lat = manualLat;
        lon = manualLon;
      }
    }

    final channels = widget.deviceId > 0
        ? (_broker.getJsonListValue<radio.RadioChannelInfo>(
              widget.deviceId,
              'Channels',
              radio.RadioChannelInfo.fromJson,
            ) ??
            const <radio.RadioChannelInfo>[])
        : const <radio.RadioChannelInfo>[];
    final radioName = widget.deviceId > 0
        ? (_broker.getValue<String>(widget.deviceId, 'FriendlyName', '') ?? '')
        : '';

    if (!mounted) return;
    await showRepeaterBookDialog(
      context,
      token: token,
      deviceId: widget.deviceId,
      radioName: radioName,
      radioChannels: channels,
      currentLat: lat,
      currentLon: lon,
    );
  }

  Future<void> _showPlusTabCustomization(Map<String, Object?> data) async {
    const knownIcons = <String, IconData>{
      'home': Icons.home_outlined,
      'radio': Icons.radio,
      'channels': Icons.view_list_outlined,
      'aprs': Icons.public,
      'messages': Icons.message_outlined,
      'settings': Icons.settings_outlined,
    };
    final rawTabs = data['tabs'];
    if (rawTabs is! List) return;
    final tabs = <String, ({String label, Widget icon})>{};
    for (final item in rawTabs) {
      if (item is! Map) continue;
      final id = item['id']?.toString() ?? '';
      final label = item['name']?.toString().trim() ?? '';
      if (!RegExp(r'^[a-z0-9-]{1,40}$').hasMatch(id) ||
          label.isEmpty ||
          tabs.containsKey(id)) {
        continue;
      }
      tabs[id] = (
        label: label,
        icon: Icon(knownIcons[id] ?? Icons.circle_outlined, size: 20),
      );
    }
    if (tabs.isEmpty) return;
    final rawDefaults = data['defaultOrder'];
    final defaultOrder = rawDefaults is List
        ? rawDefaults.map((value) => value.toString())
            .where(tabs.containsKey).toList()
        : <String>[];
    for (final id in tabs.keys) {
      if (!defaultOrder.contains(id)) defaultOrder.add(id);
    }
    final rawHidden = data['hidden'];
    final hidden = rawHidden is List
        ? rawHidden.map((value) => value.toString())
            .where(tabs.containsKey).toSet()
        : <String>{};
    final result = await showDialog<({List<String> order, Set<String> hidden})>(
      context: context,
      builder: (context) => CustomizeTabsDialog(
        tabs: tabs,
        defaultOrder: defaultOrder,
        hidden: hidden,
        available: tabs.keys.toSet(),
      ),
    );
    if (!mounted || result == null || _controller == null) return;
    final payload = jsonEncode({
      'order': result.order,
      'hidden': result.hidden.toList(),
    });
    await _controller!.runJavaScript('window.plusApplyTabPrefs($payload);');
  }

  void _onBridgeMessage(JavaScriptMessage message) {
    try {
      final data = decodeVeroBridgePayload(message.message);
      final action = data['action'] as String?;
      if (action == 'customizePlusTabs') {
        unawaited(_showPlusTabCustomization(data));
        return;
      }
      if (action == 'classic') {
        widget.onClassic();
        return;
      }
      if (action == 'webviewDiagnostic') {
        final kind = data['kind']?.toString() ?? 'javascript';
        final detail = data['message']?.toString() ?? 'No details';
        _broker.logError('[Plus WebView] $kind: $detail');
        return;
      }
      if (action == 'weatherIgnoreSync' || action == 'weatherIgnoreChanged') {
        final rawStations = data['stations'];
        if (rawStations is! List) return;
        final stations = <Map<String, Object?>>[];
        final now = DateTime.now().millisecondsSinceEpoch;
        for (final item in rawStations) {
          if (item is! Map) continue;
          final station = item['station']?.toString().trim() ?? '';
          final expiresAt = parseVeroBridgeInteger(
            item['expiresAt'], minimum: 1, maximum: 8640000000000000,
          );
          if (station.isEmpty || expiresAt == null || expiresAt <= now) continue;
          stations.add({'station': station, 'expiresAt': expiresAt});
        }
        _broker.dispatch(
          deviceId: 0,
          name: 'PlusWeatherIgnored',
          data: stations,
          store: true,
        );
        return;
      }
      if (action == 'setWxBotAuto') {
        final enabled = data['enabled'] == true;
        final rawInterval = parseVeroBridgeInteger(
          data['intervalMinutes'], minimum: 30, maximum: 240,
        );
        final interval = rawInterval != null &&
                const [30, 60, 120, 240].contains(rawInterval)
            ? rawInterval
            : 60;
        _broker.dispatch(
          deviceId: 0,
          name: 'PlusWxBotAuto',
          data: <String, Object?>{
            'enabled': enabled,
            'intervalMinutes': interval,
          },
          store: true,
        );
        return;
      }
      if (action == 'selectNoaaChannel' || action == 'leaveNoaaWeather') {
        if (widget.deviceId <= 0 ||
            (_broker.getValue<String>(widget.deviceId, 'State', '') ?? '') != 'Connected') {
          _showMessage('Connect a radio before using NOAA Weather Radio.');
          return;
        }
        final info = _broker.getValueDynamic(widget.deviceId, 'Info');
        if (info is! Map || info['supportNoaa'] != true) {
          _showMessage('This radio does not report native NOAA Weather Radio support.');
          return;
        }
        final rawLock = _broker.getValueDynamic(widget.deviceId, 'LockState');
        final lock = rawLock is Map
            ? RadioLockState.fromJson(Map<String, dynamic>.from(rawLock))
            : null;
        if (lock?.isLocked == true) {
          _showMessage('NOAA Weather Radio is unavailable while the radio is locked by another operation.');
          return;
        }
        final settings = _bluetooth.radioInstance(widget.deviceId)?.settings;
        if (settings == null) {
          _showMessage('Radio settings are not available yet. Try again when connected.');
          return;
        }
        final channel = action == 'leaveNoaaWeather'
            ? null
            : parseVeroBridgeInteger(data['channel'], minimum: 0, maximum: 6);
        if (action == 'selectNoaaChannel' && channel == null) {
          _showMessage('Choose one of the seven NOAA weather channels.');
          return;
        }
        final mac = (_broker.getValue<String>(
          widget.deviceId, 'MacAddress', '',
        ) ?? '').trim().toUpperCase();
        final radioKey = mac.isEmpty ? 'device-${widget.deviceId}' : mac;
        final rawRestore = _broker.getValueDynamic(0, 'PlusNoaaRestoreByRadio');
        final restoreMap = rawRestore is Map
            ? Map<String, Object?>.from(rawRestore)
            : <String, Object?>{};
        try {
          late final Uint8List bytes;
          if (action == 'selectNoaaChannel') {
            // Save the user's normal A-channel selection once. The radio's
            // reserved channel ID 254 enters its native NOAA tuner; it is not
            // an ordinary memory slot and no channel record is written.
            if (settings.channelA < 254) {
              restoreMap[radioKey] = <String, Object?>{
                'channelA': settings.channelA,
                'doubleChannel': settings.doubleChannel,
                'wxMode': settings.wxMode,
                'noaaCh': settings.noaaCh,
              };
              _broker.dispatch(
                deviceId: 0,
                name: 'PlusNoaaRestoreByRadio',
                data: restoreMap,
                store: true,
              );
            }
            bytes = settings.toByteArrayWith(
              channelA: 254,
              doubleChannel: 1,
              noaaCh: channel!,
              wxMode: 1,
            );
          } else {
            final saved = restoreMap[radioKey];
            if (saved is! Map) {
              _showMessage('No saved A-channel to restore. Select a normal channel in Radio to leave NOAA mode.');
              return;
            }
            final previousA = parseVeroBridgeInteger(saved['channelA'], minimum: 0, maximum: 253);
            final previousDual = parseVeroBridgeInteger(saved['doubleChannel'], minimum: 0, maximum: 3);
            final previousMode = parseVeroBridgeInteger(saved['wxMode'], minimum: 0, maximum: 3);
            final previousNoaa = parseVeroBridgeInteger(saved['noaaCh'], minimum: 0, maximum: 15);
            if (previousA == null || previousDual == null ||
                previousMode == null || previousNoaa == null) {
              _showMessage('Saved radio channel state is incomplete; choose a normal channel manually.');
              return;
            }
            bytes = settings.toByteArrayWith(
              channelA: previousA,
              doubleChannel: previousDual,
              noaaCh: previousNoaa,
              wxMode: previousMode,
            );
            restoreMap.remove(radioKey);
            _broker.dispatch(
              deviceId: 0,
              name: 'PlusNoaaRestoreByRadio',
              data: restoreMap,
              store: true,
            );
          }
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: 'WriteSettings',
            data: bytes,
            store: false,
          );
          _showMessage(action == 'leaveNoaaWeather'
              ? 'Restored your previous VFO A channel.'
              : 'NOAA Weather Radio set to channel ${channel! + 1}. Receive-only monitoring enabled.');
        } catch (error) {
          _showMessage('NOAA Weather Radio setting could not be prepared: $error');
        }
        return;
      }
      if (action == 'fmRadio') {
        final info = widget.deviceId > 0
            ? _broker.getValueDynamic(widget.deviceId, 'Info')
            : null;
        if (info is! Map || info['supportRadio'] != true) {
          _showMessage('FM broadcast radio is not supported by the connected radio.');
          return;
        }
        showFmRadioDialog(context, deviceId: widget.deviceId);
        return;
      }
      if (action == 'searchRepeaters') {
        unawaited(_openRepeaterBook());
        return;
      }
      if (action == 'openSettings') {
        widget.onClassic();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _broker.dispatch(deviceId: 0, name: 'RequestOpenSettings', data: true, store: false);
        });
        return;
      }
      if (action == 'openDtmf') {
        _openClassicTab(
          'Comms',
          requestDeviceId: 0,
          requestName: 'RequestDtmfModeFromPlus',
          requestData: true,
        );
        return;
      }
      if (action == 'openMap') {
        // Keep the Plus WebView mounted underneath this route. Android's
        // hybrid-composition WebView can render blank when moved into a Stack
        // or Offstage subtree, so the native Classic map is pushed as a route.
        unawaited(Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Live map')),
              body: const SafeArea(
                top: false,
                child: TabVisibility(visible: true, child: MapTab()),
              ),
            ),
          ),
        ));
        return;
      }
      if (action == 'openTab') {
        final tab = data['tab'] as String?;
        if (tab == null) return;
        _openClassicTab(tab);
        return;
      }
      if (action == 'openGuidedAprs') {
        _openClassicTab(
          'APRS',
          requestDeviceId: 1,
          requestName: 'RequestGuidedAprsFromPlus',
          requestData: true,
        );
        return;
      }
      if (action == 'requestWxBot') {
        _openClassicTab(
          'APRS',
          requestDeviceId: 1,
          requestName: 'RequestWxBotFromPlus',
          requestData: true,
        );
        return;
      }
      if (action == 'openBeaconSettings') {
        _openClassicTab(
          'APRS',
          requestDeviceId: 1,
          requestName: 'RequestBeaconSettingsFromPlus',
          requestData: true,
        );
        return;
      }
      if (action == 'sendPosition') {
        // Reuse the app-wide software beacon handler for a one-shot position.
        _openClassicTab(
          'APRS',
          requestDeviceId: 0,
          requestName: 'SendSoftwareBeacon',
          requestData: true,
        );
        return;
      }
      if (action == 'configurePositionBeacon') {
        _openClassicTab(
          'APRS',
          requestDeviceId: 1,
          requestName: 'RequestPositionFromPlus',
          requestData: true,
        );
        return;
      }
      if (action == 'messageContact') {
        final callsign = (data['callsign'] as String?)?.trim() ?? '';
        final draft = (data['draft'] as String?)?.trim();
        if (callsign.isEmpty && (draft == null || draft.isEmpty)) return;
        final requestedPolicy = data['policy'] is String
            ? data['policy'] as String
            : 'automatic';
        _openClassicTab(
          'APRS',
          requestDeviceId: 0,
          requestName: 'AprsMessageStation',
          requestData: <String, String>{
            'callsign': callsign,
            if (draft != null && draft.isNotEmpty) 'draft': draft,
            'policy': requestedPolicy,
          },
        );
        return;
      }
      if (action == 'connect') {
        _broker.dispatch(deviceId: 1, name: 'RadioConnect', data: true, store: false);
        return;
      }
      // TX-follow is a Plus preference, not a radio command. Accept it even
      // before a radio is connected so the initial WebView preference sync
      // is not discarded.
      if (action == 'setFollow') {
        final enabled = data['enabled'] == true;
        final holdMs = parseVeroBridgeInteger(
          data['holdMs'], minimum: 250, maximum: 10000,
        ) ?? _followHoldMs;
        _setFollow(enabled, holdMs);
        return;
      }
      if (widget.deviceId <= 0) {
        _showMessage('Connect a radio before using radio controls.');
        return;
      }
      switch (action) {
        case 'editChannel':
          final channelId = parseVeroBridgeInteger(
            data['channelId'], minimum: 0, maximum: 2147483647,
          );
          if (channelId == null) return;
          final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
            widget.deviceId, 'Channels', radio.RadioChannelInfo.fromJson,
          );
          if (channels == null ||
              !channels.any((channel) => channel.channelId == channelId)) {
            _showMessage('That memory channel is no longer available. Refresh the channel list and try again.');
            break;
          }
          unawaited(showRadioChannelDialog(
            context,
            deviceId: widget.deviceId,
            channelId: channelId,
            radioName: _broker.getValue<String>(
              widget.deviceId, 'Name', '',
            ),
          ));
          break;
        case 'savePreset':
          final name = (data['name'] as String?)?.trim() ?? '';
          final freqHz = parseVeroBridgeFrequencyHz(data['freqHz']);
          if (name.isEmpty || freqHz == null) {
            _showMessage('Choose a valid starter channel before saving.');
            break;
          }
          final rawInfo = _broker.getValueDynamic(widget.deviceId, 'Info');
          final info = rawInfo is Map
              ? RadioDevInfo.fromJson(Map<String, dynamic>.from(rawInfo))
              : null;
          if (info == null || info.channelCount <= 0) {
            _showMessage('The connected radio did not report its memory capacity.');
            break;
          }
          final loadedMemories = _broker.getJsonListValue<radio.RadioChannelInfo>(
            widget.deviceId, 'Channels', radio.RadioChannelInfo.fromJson,
          );
          if (loadedMemories == null) {
            _showMessage('Wait for the radio memory list to finish loading before saving a preset. No channel was changed.');
            break;
          }
          final memories = loadedMemories;
          final occupied = memories.map((channel) => channel.channelId).toSet();
          final emptySlot = List<int>.generate(info.channelCount, (i) => i)
              .firstWhere(
                (slot) => !occupied.contains(slot) ||
                    memories.any((channel) =>
                      channel.channelId == slot && channel.rxFreq <= 0),
                orElse: () => -1,
              );
          if (emptySlot < 0) {
            _showMessage('All radio memory slots appear to be occupied. Manage or clear a slot in Classic before saving.');
            break;
          }
          final proposed = radio.RadioChannelInfo(
            channelId: emptySlot,
            name: name,
            rxFreq: freqHz,
            txFreq: freqHz,
            rxMod: radio.RadioModulationType.fm,
            txMod: radio.RadioModulationType.fm,
            bandwidth: radio.RadioBandwidthType.narrow,
          );
          unawaited(showRadioChannelDialog(
            context,
            deviceId: widget.deviceId,
            channelId: emptySlot,
            radioName: _broker.getValue<String>(
              widget.deviceId, 'Name', '',
            ),
            proposedChannel: proposed,
          ));
          break;
        case 'selectVfo':
          final settings = _broker.getJsonValue<RadioSettings>(
            widget.deviceId, 'Settings', RadioSettings.fromJson,
          );
          final selection = resolveVeroVfoSelection(
            data['vfo'],
            currentDoubleChannel: settings?.doubleChannel,
          );
          final vfo = selection.vfoIndex;
          if (selection.enableDualChannel) {
            // The radio firmware only allows explicit A/B selection while
            // dual-channel mode is active. Do not claim selection until the
            // settings command has at least been dispatched.
            if (!_writeRadioSettings(dualChannel: 2)) return;
            _setManualVfo(vfo);
            _showMessage('VFO B selected; dual-channel mode is now enabled.');
          } else {
            _broker.dispatch(
              deviceId: widget.deviceId,
              name: 'SwitchVfo',
              data: vfo,
              store: false,
            );
            _setManualVfo(vfo);
          }
          break;
        case 'loadChannel':
          final channelId = parseVeroBridgeInteger(
            data['channelId'], minimum: 0, maximum: 2147483647,
          );
          if (channelId == null) return;
          final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
            widget.deviceId, 'Channels', radio.RadioChannelInfo.fromJson,
          ) ?? const <radio.RadioChannelInfo>[];
          final currentSettings = _broker.getJsonValue<RadioSettings>(
            widget.deviceId, 'Settings', RadioSettings.fromJson,
          );
          final selection = resolveVeroChannelLoad(
            requestedChannelId: channelId,
            requestedVfo: data['vfo'] is String ? data['vfo'] as String : 'A',
            channels: channels.map((channel) => VeroBridgeChannel(
              channelId: channel.channelId,
              name: channel.name,
            )).toList(),
            currentDoubleChannel: currentSettings?.doubleChannel,
          );
          if (selection.error == VeroChannelLoadError.channelUnavailable) {
            _showMessage('That channel is no longer available. Refresh the channel list and try again.');
            return;
          }
          if (selection.error == VeroChannelLoadError.aprsReservedForB) {
            _showMessage('APRS is reserved for B in Plus. Choose a voice channel for A.');
            return;
          }
          if (!_writeRadioSettings(
            channelA: selection.vfoIndex == 1 ? selection.channelIndex : null,
            channelB: selection.vfoIndex == 2 ? selection.channelIndex : null,
            dualChannel: selection.dualChannel,
          )) return;
          if (selection.disableAprsMode) {
            final radioKey = _aprsModeRadioKey();
            if (radioKey != null) {
              _saveAprsModeRecord(radioKey, {'enabled': false});
              _aprsModeExpectedBIndex = null;
            }
          }
          _setManualVfo(selection.vfoIndex);
          if (selection.vfoIndex == 2 && currentSettings?.doubleChannel == 0) {
            _showMessage('Channel loaded into B; dual-channel mode is now enabled.');
          }
          break;
        case 'setAppVolume':
          if (!_supportsAppAudioChannel) break;
          final volume = (data['level'] as num?)?.toDouble();
          if (volume == null || !volume.isFinite || volume < 0 || volume > 1) {
            _showMessage('Application volume must be between 0 and 100%.');
            break;
          }
          _broker.dispatch(
            deviceId: 0,
            name: 'OutputVolume',
            data: volume,
            store: true,
          );
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: 'SetOutputVolume',
            data: (volume * 100).round(),
            store: false,
          );
          break;
        case 'setAppMute':
          if (!_supportsAppAudioChannel) break;
          final muted = data['muted'] == true;
          // Match AudioTab: the radio's Mute state subscription updates
          // the control after the existing command is handled.
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: 'SetMute',
            data: muted,
            store: false,
          );
          break;
        case 'setRadioAudio':
          if (!_supportsAppAudioChannel || widget.deviceId <= 0 ||
              _broker.getValue<String>(widget.deviceId, 'State', 'Disconnected') != 'Connected') {
            _showMessage('Connect a supported radio before enabling radio audio.');
            break;
          }
          final enabled = data['enabled'] == true;
          // Match AudioTab: persist the preference and use the existing radio
          // audio lifecycle rather than creating a Plus-specific stream.
          _broker.dispatch(deviceId: 0, name: 'AudioEnabled', data: enabled, store: true);
          _broker.dispatch(deviceId: widget.deviceId, name: 'SetAudio', data: enabled, store: false);
          break;
        case 'setMicGain':
          final gain = parseVeroBridgeMicrophoneGain(data['level']);
          if (gain == null) {
            _showMessage('Microphone gain must be between 1× and 8×.');
            break;
          }
          _broker.dispatch(deviceId: 0, name: 'MicrophoneGain', data: gain, store: true);
          break;
        case 'setRadioVolume':
          final level = parseVeroBridgeInteger(
            data['level'], minimum: 0, maximum: 15,
          );
          if (level == null) {
            _showMessage('Radio volume must be between 0 and 15.');
            break;
          }
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: 'SetVolumeLevel',
            data: level,
            store: false,
          );
          // Mirror the existing Audio tab's optimistic volume update so Plus
          // and Classic stay synchronized while the radio confirms the value.
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: 'Volume',
            data: level,
            store: true,
          );
          break;
        case 'tune':
          final freqHz = parseVeroBridgeFrequencyHz(data['freqHz']);
          final vfo = data['vfo'] == 'B' ? 2 : 1;
          if (freqHz == null ||
              !tuneVfoFrequency(
                _broker,
                deviceId: widget.deviceId,
                frequencyHz: freqHz,
                vfo: vfo,
              )) {
            _showMessage('Could not tune VFO ' + (vfo == 2 ? 'B' : 'A') + '. Connect and unlock the radio, then choose a frequency within its supported bands.');
          } else {
            _setManualVfo(vfo);
          }
          break;
        case 'tuneAprsB':
          final freqHz = parseVeroBridgeFrequencyHz(data['freqHz']);
          if (freqHz == null) {
            _showMessage('Enter a valid APRS frequency.');
          } else {
            _writeAprsBFrequency(freqHz);
          }
          break;
        case 'setAprsDefaultFrequency':
          final savedDefault = _broker.getValue<int>(
            0, 'AprsDefaultFrequencyHz', null,
          );
          final defaultHz = savedDefault ??
              (regionalAprsDefaultFrequencyMhz() * 1000000).round();
          _writeAprsBFrequency(defaultHz);
          break;
        case 'saveAprsDefaultFrequencySetting':
          final freqHz = parseVeroBridgeInteger(
            data['freqHz'], minimum: 1, maximum: 2147483647,
          );
          if (freqHz == null) {
            _showMessage('Enter a valid default APRS frequency.');
            break;
          }
          _broker.dispatch(
            deviceId: 0,
            name: 'AprsDefaultFrequencyHz',
            data: freqHz,
            store: true,
          );
          _showMessage('Default APRS frequency saved.');
          break;
        case 'toggleAprsBMode':
          _setAprsBMode(data['enabled'] == true);
          break;
        case 'dualWatch':
          final enabled = data['enabled'] == true;
          final current = _broker.getJsonValue<RadioSettings>(widget.deviceId, 'Settings', RadioSettings.fromJson);
          final status = _broker.getJsonValue<RadioHtStatus>(widget.deviceId, 'HtStatus', RadioHtStatus.fromJson);
          final selected = status?.doubleChannel.index ?? current?.doubleChannel ?? 1;
          _writeRadioSettings(dualChannel: enabled ? (selected == 2 ? 2 : 1) : 0);
          break;
        case 'scan':
          _writeRadioSettings(scan: data['enabled'] == true);
          break;
         case 'pttStart':
          _broker.dispatch(deviceId: 0, name: 'ModernPttStart', data: true, store: false);
          break;
        case 'pttStop':
          _broker.dispatch(deviceId: 0, name: 'ModernPttStop', data: true, store: false);
          break;        case 'squelch':
          final level = parseVeroBridgeInteger(
            data['level'], minimum: 0, maximum: 15,
          );
          // RadioSettings encodes squelch in the low four bits (0–15). 
          if (level == null || level < 0 || level > 15) {
            _showMessage('Squelch level must be between 0 and 15.');
            break;
          }
          _writeRadioSettings(squelchLevel: level);
          break;
        case 'setPower':
          final settings = _broker.getJsonValue<RadioSettings>(
            widget.deviceId, 'Settings', RadioSettings.fromJson,
          );
          final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
            widget.deviceId, 'Channels', radio.RadioChannelInfo.fromJson,
          );
          final vfoChannels = _broker.getJsonListValue<radio.RadioChannelInfo>(
            widget.deviceId, 'VfoChannels', radio.RadioChannelInfo.fromJson,
          ) ?? const <radio.RadioChannelInfo>[];
          final level = parseVeroBridgePowerLevel(data['level']);
          if (settings == null || channels == null || level == null) return;
          final vfoB = data['vfo'] == 'B';
          final channelIndex = vfoB ? settings.channelB : settings.channelA;
          final channel = resolveVeroPowerChannel(
            channelIndex: channelIndex,
            channelCount: channels.length,
            channels: channels,
            vfoChannels: vfoChannels,
          );
          if (channel == null) {
            _showMessage('Wait for the radio to load this channel before changing its power.');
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
        case 'setTalkAround':
          final settings = _broker.getJsonValue<RadioSettings>(
            widget.deviceId, 'Settings', RadioSettings.fromJson,
          );
          final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
            widget.deviceId, 'Channels', radio.RadioChannelInfo.fromJson,
          );
          if (settings == null || channels == null) return;
          final vfoB = data['vfo'] == 'B';
          final channelIndex = vfoB ? settings.channelB : settings.channelA;
          final vfoChannels = _broker.getJsonListValue<radio.RadioChannelInfo>(
            widget.deviceId, 'VfoChannels', radio.RadioChannelInfo.fromJson,
          ) ?? const <radio.RadioChannelInfo>[];
          if (channelIndex < 0 ||
              channelIndex >= channels.length ||
              radio.isVfoChannelId(channelIndex, channels.length) ||
              vfoChannels.any((candidate) => candidate.channelId == channelIndex)) {
            _showMessage('Talk-around is available for loaded memory channels only.');
            return;
          }
          final channel = channels[channelIndex];
          if (!isVeroTalkAroundAvailable(
            isMemoryChannel: true,
            channelName: channel.name,
          )) {
            _showMessage('Talk-around is unavailable on the APRS channel.');
            return;
          }
          _broker.dispatch(
            deviceId: widget.deviceId,
            name: 'WriteChannel',
            data: channel.copyWith(talkAround: data['enabled'] == true),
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

  /// Writes the APRS memory channel assigned to B and relies on the radio's
  /// WRITE_RF_CH acknowledgement/readback before the displayed frequency moves.
  /// This is deliberately separate from VfoTune, which only selects/tunes A.
  void _writeAprsBFrequency(int frequencyHz) {
    if (widget.deviceId <= 0 || frequencyHz <= 0 ||
        _broker.getValue<String>(
          widget.deviceId, 'State', 'Disconnected',
        ) != 'Connected') {
      _showMessage('Connect a radio and enter a valid frequency.');
      return;
    }
    if (_pendingAprsBChannelId != null) {
      _showMessage('Wait for the radio to confirm the previous APRS frequency change.');
      return;
    }
    final lock = _broker.getValueDynamic(widget.deviceId, 'LockState');
    if (lock is Map &&
        (lock['isLocked'] == true || lock['IsLocked'] == true)) {
      _showMessage('Unlock the radio before changing the APRS frequency.');
      return;
    }
    final settings = _broker.getJsonValue<RadioSettings>(
      widget.deviceId, 'Settings', RadioSettings.fromJson,
    );
    final channels = _broker.getJsonListValue<radio.RadioChannelInfo>(
      widget.deviceId, 'Channels', radio.RadioChannelInfo.fromJson,
    );
    if (settings == null || channels == null ||
        settings.channelB < 0 || settings.channelB >= channels.length) {
      _showMessage('APRS frequency editing requires APRS to be loaded into Channel B.');
      return;
    }
    if ((_broker.getValue<bool>(
          widget.deviceId, 'FreqModeActive', false,
        ) ?? false) &&
        settings.vfoX == 2) {
      _showMessage('Exit free-tune mode on B before editing the APRS memory frequency.');
      return;
    }
    final channel = channels[settings.channelB];
    if (channel.name != 'APRS') {
      _showMessage('Channel B is not assigned to APRS. Load the APRS channel into B first.');
      return;
    }
    if (channel.fixedFreq) {
      _showMessage('This APRS channel has a fixed frequency and cannot be retuned.');
      return;
    }
    final ranges = _broker.getValueDynamic(widget.deviceId, 'FreqRanges');
    if (!isAprsFrequencyWithinRadioCapability(frequencyHz, ranges)) {
      _showMessage('That frequency is outside the radio\'s reported FM transmit/receive ranges, or its band data has not loaded yet.');
      return;
    }
    _setManualVfo(2);
    _pendingAprsBChannelId = channel.channelId;
    _pendingAprsBFrequencyHz = frequencyHz;
    _aprsBWriteAcknowledged = false;
    _broker.dispatch(
      deviceId: widget.deviceId,
      name: 'WriteChannel',
      data: channel.copyWith(rxFreq: frequencyHz, txFreq: frequencyHz),
      store: false,
    );
    _aprsBWriteTimer?.cancel();
    _aprsBWriteTimer = Timer(const Duration(seconds: 8), () {
      if (_pendingAprsBChannelId != channel.channelId ||
          _pendingAprsBFrequencyHz != frequencyHz) return;
      _pendingAprsBChannelId = null;
      _pendingAprsBFrequencyHz = null;
      _aprsBWriteAcknowledged = false;
      _aprsBWriteTimer = null;
      _showMessage('No confirmation was received from the radio. The displayed frequency was not changed.');
    });
    _showMessage('APRS frequency change requested. The display updates after the radio confirms it.');
  }

  void _handleChannelWriteResult(Object? data) {
    if (data is! Map || _pendingAprsBChannelId == null) return;
    final channelId = (data['channelId'] as num?)?.toInt();
    final requestedRxFreq = (data['rxFreq'] as num?)?.toInt();
    if (channelId != _pendingAprsBChannelId ||
        requestedRxFreq != _pendingAprsBFrequencyHz) return;
    if (data['success'] == true) {
      // WRITE_RF_CH acceptance is not the displayed-state confirmation. Keep
      // waiting for the subsequent READ_RF_CH to publish the updated channel.
      _aprsBWriteAcknowledged = true;
      return;
    }
    _aprsBWriteTimer?.cancel();
    _aprsBWriteTimer = null;
    _pendingAprsBChannelId = null;
    _pendingAprsBFrequencyHz = null;
    _aprsBWriteAcknowledged = false;
    final status = (data['status'] as num?)?.toInt();
    final message = status == null
        ? 'The radio rejected the APRS frequency change.'
        : 'The radio rejected the APRS frequency change (status $status).';
    _showMessage(message);
  }

  void _confirmAprsBReadback() {
    if (!_aprsBWriteAcknowledged ||
        _pendingAprsBChannelId == null ||
        _pendingAprsBFrequencyHz == null) return;
    final settings = _broker.getJsonValue<RadioSettings>(
      widget.deviceId, 'Settings', RadioSettings.fromJson,
    );
    final channels = _broker.getJsonListValue<RadioChannelInfo>(
      widget.deviceId, 'Channels', RadioChannelInfo.fromJson,
    );
    if (settings == null || channels == null ||
        settings.channelB < 0 || settings.channelB >= channels.length) return;
    final channel = channels[settings.channelB];
    if (channel.channelId != _pendingAprsBChannelId ||
        channel.rxFreq != _pendingAprsBFrequencyHz ||
        channel.txFreq != _pendingAprsBFrequencyHz) return;
    _aprsBWriteTimer?.cancel();
    _aprsBWriteTimer = null;
    _pendingAprsBChannelId = null;
    _pendingAprsBFrequencyHz = null;
    _aprsBWriteAcknowledged = false;
    _showMessage('APRS frequency confirmed by the radio.');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _wxBotAutoTimer?.cancel();
    _wxBotPendingTimer?.cancel();
    _aprsBWriteTimer?.cancel();
    _aprsBWriteTimer = null;
    _pendingAprsBChannelId = null;
    _pendingAprsBFrequencyHz = null;
    _aprsBWriteAcknowledged = false;
    _followTimer?.cancel();
    if (_followActiveVfo != null &&
        (_manualVfoIndex == 1 || _manualVfoIndex == 2) &&
        widget.deviceId > 0) {
      _broker.dispatch(
        deviceId: widget.deviceId,
        name: 'SwitchVfo',
        data: _manualVfoIndex,
        store: false,
      );
    }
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
          const Text('The Plus interface is currently supported on Android, iOS and macOS. Use Classic on this platform.', textAlign: TextAlign.center),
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
      Expanded(
        // Keep the Android platform view as a direct flex child rather than
        // positioning it inside a Stack. Some Android WebView composition
        // paths can allocate the platform surface but fail to paint it when
        // stacked with offstage Flutter children, producing a blank Plus page.
        child: Column(children: [
          Expanded(child: _buildWebView()),
          // Keep the existing APRS decoder/message tracker alive while Plus
          // is visible. It publishes decoded live activity for the Plus screen,
          // avoiding a second APRS parser or a stale Classic-only feed.
          const Offstage(
            offstage: true,
            child: TabVisibility(visible: false, child: AprsTab()),
          ),
          // Keep HTCommander's existing PTT/microphone controller alive while
          // Plus is visible. It is invisible but receives bridge start/stop
          // events, so there is only one audio transmission implementation.
          const Offstage(offstage: true, child: CommsTab()),
        ]),
      ),
    ]);
  }
}
