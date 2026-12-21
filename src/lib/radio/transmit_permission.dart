/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0
*/

/// Parses the global transmit permission using a fail-closed policy.
/// Missing, malformed, and unsupported values never grant RF permission.
bool transmitPermissionEnabled(Object? value) {
  if (value is bool) return value;
  if (value is int) return value == 1;
  if (value is String) return int.tryParse(value.trim()) == 1;
  return false;
}

/// Whether a voice-PCM broker payload may enter the audio transmit engine.
/// When permission is disabled, only an explicit hold release is accepted so
/// a producer can always unkey an already-active transmission.
bool mayAcceptVoiceTransmit({
  required bool allowed,
  required Object? payload,
}) {
  if (allowed) return true;
  if (payload is! Map) return false;
  return (payload['hold'] ?? payload['Hold']) == false;
}
