/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
http://www.apache.org/licenses/LICENSE-2.0
*/

/// Returns true only when live radio status positively identifies voice VFO A
/// receiving while the APRS memory channel is assigned to VFO B.
///
/// Unknown status fails open. APRS-on-A and APRS satellite operation are
/// intentionally excluded so legacy APRS behavior is preserved.
bool shouldSuppressAprsBReceive({
  required int channelAId,
  required int channelBId,
  required int aprsChannelId,
  required int currentChannelId,
  required bool isReceiving,
  required bool isTransmitting,
  bool isAprsSatellite = false,
  bool isVoiceTransmitHeld = false,
}) {
  if (isAprsSatellite || aprsChannelId < 0) return false;
  final aprsIsAssignedOnlyToB =
      channelBId == aprsChannelId && channelAId != aprsChannelId;
  if (!aprsIsAssignedOnlyToB) return false;
  if (isVoiceTransmitHeld) return true;
  if (!isReceiving || isTransmitting) return false;
  return currentChannelId == channelAId;
}

/// Whether the radio's own position-change beacon notification may be enabled.
///
/// APRS-on-B uses the app's hardware-TNC queue so voice A can take priority.
/// The radio's internal position beacon bypasses that queue and cannot be
/// arbitrated by the app. Until firmware offers a safe channel-aware gate,
/// suppress its notification in APRS-on-B mode. Unknown channel assignment
/// also defers registration during startup, avoiding a beacon before the mode
/// can be identified.
bool shouldRegisterRadioPositionBeacon({
  required bool locationSharingRequested,
  required bool channelAssignmentKnown,
  required bool aprsAssignedToB,
}) {
  return locationSharingRequested &&
      channelAssignmentKnown &&
      !aprsAssignedToB;
}
