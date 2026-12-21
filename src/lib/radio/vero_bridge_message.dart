/*
Original HTCommander.plus Plus integration: Nick Duda, N9ASE.
Covered by the repository's PLUS-LICENSE.
HTCommander upstream code remains under its original Apache License 2.0.
*/

import 'dart:convert';

/// Decodes the JSON boundary shared by the Plus WebView and native radio UI.
///
/// The WebView is an external input boundary: malformed JSON and non-object
/// payloads must be rejected before any radio command is considered.
Map<String, dynamic> decodeVeroBridgePayload(String message) {
  final decoded = jsonDecode(message);
  if (decoded is! Map) {
    throw const FormatException('Plus bridge payload must be a JSON object.');
  }
  return Map<String, dynamic>.from(decoded);
}

/// Resolves the requested Plus VFO and whether selecting B requires enabling
/// dual-channel mode first. The firmware cannot explicitly select B while
/// dual-channel mode is disabled.
class VeroVfoSelection {
  final int vfoIndex;
  final bool enableDualChannel;

  const VeroVfoSelection({
    required this.vfoIndex,
    required this.enableDualChannel,
  });
}

VeroVfoSelection resolveVeroVfoSelection(
  Object? requestedVfo, {
  required int? currentDoubleChannel,
}) {
  final vfoIndex = requestedVfo == 'B' ? 2 : 1;
  return VeroVfoSelection(
    vfoIndex: vfoIndex,
    enableDualChannel: vfoIndex == 2 && currentDoubleChannel == 0,
  );
}

/// Parses a positive whole-number frequency from an untrusted WebView payload.
/// Amateur band-plan policy is intentionally not applied here.
int? parseVeroBridgeFrequencyHz(Object? value) {
  if (value is! num || !value.isFinite || value <= 0 ||
      value != value.roundToDouble()) {
    return null;
  }
  return value.toInt();
}

/// Parses the three supported channel power levels: Low=0, Medium=1, High=2.
int? parseVeroBridgePowerLevel(Object? value) {
/// Parses the shared microphone gain multiplier (1×–8×) from Plus input.
double? parseVeroBridgeMicrophoneGain(Object? value) {
  if (value is! num || !value.isFinite) return null;
  final gain = value.toDouble();
  return gain >= 1.0 && gain <= 8.0 ? gain : null;
}


  if (value is! num || !value.isFinite ||
      value != value.roundToDouble()) {
    return null;
  }
  final level = value.toInt();
  return level >= 0 && level <= 2 ? level : null;
}

/// Parses a bounded whole-number setting from an untrusted Plus bridge payload.
/// Fractional values are rejected rather than silently rounded or truncated.
int? parseVeroBridgeInteger(
  Object? value, {
  required int minimum,
  required int maximum,
}) {
  if (value is! num || !value.isFinite ||
      value != value.roundToDouble()) {
    return null;
  }
  final parsed = value.toInt();
  return parsed >= minimum && parsed <= maximum ? parsed : null;
}

/// Minimal channel data needed to validate a Plus channel-load request.
class VeroBridgeChannel {
  final int channelId;
  final String name;

  const VeroBridgeChannel({
    required this.channelId,
    required this.name,
  });
}

enum VeroChannelLoadError {
  channelUnavailable,
  aprsReservedForB,
}

/// A validated channel-load operation. [channelIndex] is the index expected by
/// RadioSettings; [vfoIndex] is the selected VFO (A=1, B=2).
class VeroChannelLoadSelection {
  final int channelIndex;
  final int vfoIndex;
  final int? dualChannel;
  final bool disableAprsMode;
  final VeroChannelLoadError? error;

  const VeroChannelLoadSelection._({
    this.channelIndex = -1,
    this.vfoIndex = 1,
    this.dualChannel,
    this.disableAprsMode = false,
    this.error,
  });

  bool get isValid => error == null;
}

VeroChannelLoadSelection resolveVeroChannelLoad({
  required int requestedChannelId,
  required String requestedVfo,
  required List<VeroBridgeChannel> channels,
  required int? currentDoubleChannel,
}) {
  final channelIndex = channels.indexWhere(
    (channel) => channel.channelId == requestedChannelId,
  );
  if (channelIndex < 0) {
    return const VeroChannelLoadSelection._(
      error: VeroChannelLoadError.channelUnavailable,
    );
  }

  final vfoIndex = requestedVfo == 'B' ? 2 : 1;
  final isAprs = channels[channelIndex].name.trim().toUpperCase() == 'APRS';
  if (vfoIndex == 1 && isAprs) {
    return const VeroChannelLoadSelection._(
      error: VeroChannelLoadError.aprsReservedForB,
    );
  }

  return VeroChannelLoadSelection._(
    channelIndex: channelIndex,
    vfoIndex: vfoIndex,
    dualChannel: vfoIndex == 2
        ? 2
        : (currentDoubleChannel != null && currentDoubleChannel != 0 ? 1 : null),
    disableAprsMode: vfoIndex == 2 && !isAprs,
  );
}
