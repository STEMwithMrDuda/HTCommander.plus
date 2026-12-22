/*
Copyright 2026 Ylian Saint-Hilaire

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

   http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/

//
// allstar_client.dart - AllStarLink internet radio for Data Broker device 202.
//
// Orchestrates a single outbound IAX2 call to a saved node (client-to-node,
// DVSwitch / iaxrpt style) and exposes a simple online/connecting/in-call
// lifecycle. Networking is injected so the orchestration is unit-testable
// without real sockets; the IAX2 protocol itself lives in [Iax2Call].
//

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'allstar_audio.dart';
import 'allstar_node.dart';
import 'iax2_call.dart';
import 'iax2_network.dart';

/// Data Broker device id for the internet-only AllStarLink radio.
const int allStarDeviceId = 202;

/// IAX2 username matched by a node's `[allstar-public]` context for AllStarLink
/// portal (Web Transceiver) authentication.
const String allStarPublicUser = 'allstar-public';

/// Fixed IAX2 secret used to satisfy the `[allstar-public]` MD5 challenge; the
/// real authorization is the WT token carried in the CallerID name.
const String allStarPublicSecret = 'allstar';

/// High-level state of the AllStarLink client.
enum AllStarClientState { offline, online, connecting, inCall }

class AllStarClient {
  final Iax2Network network;

  /// Fired with decoded 8 kHz mono PCM received from the node.
  void Function(Int16List pcm8k)? onAudio;

  /// Fired on client-state transitions.
  void Function(AllStarClientState state)? onStateChanged;

  /// Fired with human-readable protocol diagnostics for the Debug tab.
  void Function(String message)? onDiagnostic;

  /// Fired with a text message received from the node (IAX2 TEXT frame).
  void Function(String text)? onText;

  /// Fired with the node currently being called / in a call, or null.
  void Function(AllStarNode? node)? onConnectedNode;

  AllStarClient({required this.network});

  AllStarClientState _state = AllStarClientState.offline;
  AllStarClientState get state => _state;

  StreamSubscription<Iax2Datagram>? _rxSub;
  Iax2Call? _call;
  // Calls that have been asked to hang up and are retransmitting their HANGUP
  // until the node ACKs it. Kept alive (and fed datagrams) so a lost first
  // HANGUP cannot leave a stale session on the node.
  final List<Iax2Call> _closingCalls = <Iax2Call>[];
  AllStarNode? _node;
  bool _opened = false;
  Future<void>? _opening;
  Future<void>? _closing;
  final Random _rand = Random();

  // Outbound PCM accumulated into whole 160-sample (20 ms) voice frames.
  final List<int> _txBuffer = <int>[];

  AllStarNode? get connectedNode =>
      (_state == AllStarClientState.inCall || _state == AllStarClientState.connecting)
          ? _node
          : null;

  void _setState(AllStarClientState s) {
    if (_state == s) return;
    _state = s;
    onStateChanged?.call(s);
  }

  /// Opens the UDP transport and moves to the online (ready) state.
  /// Concurrent opens share one operation; an open requested during close is
  /// queued behind it so the datagram stream is never attached mid-teardown.
  Future<void> open() {
    // A close may have started but not yet flipped _opened to false while it
    // awaits subscription teardown. Queue the reopen behind that close first.
    final closing = _closing;
    if (closing != null) return closing.then((_) => open());
    if (_opened) return Future<void>.value();
    final existing = _opening;
    if (existing != null) return existing;

    late final Future<void> opening;
    opening = (() async {
      try {
        await network.open();
        _rxSub = network.datagramsIn.listen(_onDatagram);
        _opened = true;
        _setState(AllStarClientState.online);
      } catch (error, stackTrace) {
        try {
          await _rxSub?.cancel();
        } catch (cleanupError) {
          try {
            onDiagnostic?.call(
              'AllStar partial open subscription cleanup failed: $cleanupError',
            );
          } catch (_) {}
        } finally {
          _rxSub = null;
        }
        _opened = false;
        try {
          _setState(AllStarClientState.offline);
        } catch (_) {}
        try {
          await network.close();
        } catch (cleanupError) {
          try {
            onDiagnostic?.call(
              'AllStar partial open transport cleanup failed: $cleanupError',
            );
          } catch (_) {}
        }
        Error.throwWithStackTrace(error, stackTrace);
      }
    })().whenComplete(() {
      if (identical(_opening, opening)) _opening = null;
    });
    _opening = opening;
    return opening;
  }

  /// Places an outbound IAX2 call to [node]. Any existing call is dropped first.
  /// For account (Web Transceiver) nodes, [wtToken] is the portal token sent as
  /// the CallerID name for the node to validate.
  ///
  /// For node-credential calls, [callSign] is sent as the IAX2 CallerID name and
  /// [callerNumber] (the operator's own node number) as the CallerID number, so
  /// ASL3 nodes — which derive `CALLSIGN` from `CALLERID(name)` and expect a
  /// numeric `CALLERID(number)` — accept the call instead of rejecting a null
  /// CallerID.
  void connectTo(AllStarNode node,
      {String? wtToken, String? callSign, String? callerNumber}) {
    if (!_opened) return;
    _endCall();
    _node = node;
    _txBuffer.clear();

    final bool account = node.authMode == AllStarAuthMode.account;
    final String host = node.effectiveHost;
    final int port = node.effectivePort;

    final String? myCallSign =
        (callSign != null && callSign.trim().isNotEmpty) ? callSign.trim() : null;
    final String? myNumber =
        (callerNumber != null && callerNumber.trim().isNotEmpty)
            ? callerNumber.trim()
            : null;

    onDiagnostic?.call(
      'Calling node ${node.nodeNumber} at $host:$port ('
      '${account ? 'account/Web Transceiver authentication' : 'user ${node.iaxUser}'})',
    );
    if (account && (wtToken == null || wtToken.isEmpty)) {
      onDiagnostic?.call(
        'Missing Web Transceiver access token. Authorize your account in Settings > AllStarLink first.',
      );
    }

    final Iax2Call call = Iax2Call(
      username: account ? allStarPublicUser : node.iaxUser,
      secret: account ? allStarPublicSecret : node.iaxSecret,
      calledNumber: node.nodeNumber,
      callingNumber: account ? node.nodeNumber : myNumber,
      callingName: account ? wtToken : myCallSign,
      onSend: (Uint8List d) => network.send(host, port, d),
      onAudio: (Int16List pcm) => onAudio?.call(pcm),
      onStateChanged: _onCallState,
      onDiagnostic: onDiagnostic,
      onText: (String text) => onText?.call(text),
      onHangupCause: (String cause) =>
          onDiagnostic?.call('Node returned: $cause'),
    );
    _call = call;
    _setState(AllStarClientState.connecting);
    onConnectedNode?.call(node);
    call.connect(srcCallNumber: 1 + _rand.nextInt(0x7FFE));
  }

  /// Ends the active call but stays online (ready to place another).
  void disconnect() {
    _endCall();
    if (_opened) _setState(AllStarClientState.online);
  }

  /// Sends outbound 8 kHz mono PCM to the node, framing it into 20 ms frames.
  /// Returns the number of compressed payload bytes actually put on the wire (0
  /// if no call is up), so callers can confirm audio is reaching the node.
  int sendAudio(Int16List pcm8k) {
    final Iax2Call? call = _call;
    if (call == null || call.state != Iax2CallState.up) return 0;
    for (final int s in pcm8k) {
      _txBuffer.add(s);
    }
    int bytesSent = 0;
    while (_txBuffer.length >= allStarGsmFrameSamples) {
      final Int16List frame = Int16List(allStarGsmFrameSamples);
      for (int i = 0; i < allStarGsmFrameSamples; i++) {
        frame[i] = _txBuffer[i];
      }
      _txBuffer.removeRange(0, allStarGsmFrameSamples);
      bytesSent += call.sendVoiceFrame(frame);
    }
    return bytesSent;
  }

  /// Drops any partial outbound voice buffer (end of a PTT burst).
  void flushAudio() => _txBuffer.clear();

  /// Sends [text] to the connected node as an IAX2 TEXT frame. No-op unless a
  /// call is up.
  void sendText(String text) => _call?.sendText(text);

  /// Closes the transport and releases resources.
  /// If open is still in progress, wait for it before tearing the transport
  /// down; repeated close requests share the same cleanup operation.
  Future<void> close() {
    final existing = _closing;
    if (existing != null) return existing;
    final opening = _opening;

    late final Future<void> closing;
    closing = (() async {
      if (opening != null) {
        try {
          await opening;
        } catch (_) {
          // A failed open can still have partially allocated network resources.
        }
      }
      _endCall();
      // Force any still-closing calls to finish immediately; we are going offline.
      for (final Iax2Call c in _closingCalls) {
        c.disconnect();
      }
      _closingCalls.clear();
      final rxSub = _rxSub;
      _rxSub = null;
      try {
        if (rxSub != null) await rxSub.cancel();
      } catch (error) {
        try {
          onDiagnostic?.call(
            'AllStar receive subscription cleanup failed: $error',
          );
        } catch (_) {}
      }
      _opened = false;
      _setState(AllStarClientState.offline);
      await network.close();
    })().whenComplete(() {
      if (identical(_closing, closing)) _closing = null;
    });
    _closing = closing;
    return closing;
  }

  void _endCall() {
    final Iax2Call? call = _call;
    _call = null;
    _txBuffer.clear();
    if (call != null) {
      call.disconnect();
      // If the HANGUP still needs acknowledging, keep the call so it can
      // retransmit and receive the ACK before it is discarded.
      if (call.isClosing) _closingCalls.add(call);
    }
    if (_node != null) {
      _node = null;
      onConnectedNode?.call(null);
    }
  }

  void _onCallState(Iax2CallState s) {
    switch (s) {
      case Iax2CallState.up:
        _setState(AllStarClientState.inCall);
        onConnectedNode?.call(_node);
        break;
      case Iax2CallState.hungUp:
        // The call ended on its own (remote hangup, reject, timeout).
        _call = null;
        _txBuffer.clear();
        if (_node != null) {
          _node = null;
          onConnectedNode?.call(null);
        }
        if (_opened) _setState(AllStarClientState.online);
        break;
      case Iax2CallState.connecting:
      case Iax2CallState.idle:
        break;
    }
  }

  void _onDatagram(Iax2Datagram dg) {
    // Deliver to the active call and to any calls still tearing down so their
    // HANGUP retransmits can be acknowledged. Each call matches frames by call
    // number, so only the intended one acts on a given datagram.
    _call?.handleDatagram(dg.data);
    if (_closingCalls.isNotEmpty) {
      for (final Iax2Call c in List<Iax2Call>.of(_closingCalls)) {
        c.handleDatagram(dg.data);
      }
      _closingCalls.removeWhere((Iax2Call c) => !c.isClosing);
    }
  }
}
