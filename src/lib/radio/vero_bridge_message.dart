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
