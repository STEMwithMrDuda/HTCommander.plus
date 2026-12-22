/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0
*/

enum AprsLinkPolicy {
  automatic,
  rfOnly,
  internetOnly,
  both;

  bool get permitsRf => this == rfOnly || this == both;
  bool get permitsInternet => this == internetOnly || this == both;

  AprsLinkPolicy resolve({required int radioDeviceId, required bool internetEnabled}) {
    if (this != automatic) return this;
    if (radioDeviceId < 0) return internetOnly;
    return internetEnabled ? both : rfOnly;
  }
}

/// Whether APRS-IS can carry an outgoing message for this station.
bool aprsInternetTransmitAvailable({
  required bool enabled,
  required bool allowTransmit,
  required String callsign,
}) =>
    enabled && allowTransmit && callsign.trim().isNotEmpty;

/// Parses the compact delivery choices passed by the Plus compose handoff.
AprsLinkPolicy? parseAprsLinkPolicy(Object? value) {
  if (value is! String) return null;
  switch (value.trim().toLowerCase()) {
    case 'automatic':
      return AprsLinkPolicy.automatic;
    case 'rf':
    case 'rfonly':
      return AprsLinkPolicy.rfOnly;
    case 'internet':
    case 'internetonly':
      return AprsLinkPolicy.internetOnly;
    case 'both':
      return AprsLinkPolicy.both;
    default:
      return null;
  }
}
