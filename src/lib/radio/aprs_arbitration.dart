/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
http://www.apache.org/licenses/LICENSE-2.0
*/

/// Returns true when APRS is assigned only to VFO B and either a voice
/// transmit hold is active or live radio status positively identifies voice
/// VFO A receiving.
///
/// Unknown receive status fails open when no voice hold is active. APRS-on-A
/// and APRS satellite operation are intentionally excluded.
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

/// Whether receive-follow may temporarily select the receiving VFO for voice PTT.
/// APRS memory traffic is deliberately excluded so an APRS-on-B receive on B
/// cannot redirect voice transmission away from the user's selected voice VFO.
bool shouldFollowReceivedVfo({
  required int receivingVfo,
  required bool receivingChannelIsAprs,
}) {
  return (receivingVfo == 1 || receivingVfo == 2) &&
      !receivingChannelIsAprs;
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

/// True while an APRS hardware-TNC frame has started but still owns the
/// transmitter. The continuation fragments remain part of that same frame,
/// even in the gap between two fragment acknowledgements.
bool isAprsTncFrameInProgress({
  required bool aprsFragmentInFlight,
  required bool aprsContinuationQueued,
}) =>
    aprsFragmentInFlight || aprsContinuationQueued;
