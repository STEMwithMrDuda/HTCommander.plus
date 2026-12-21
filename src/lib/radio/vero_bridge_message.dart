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
