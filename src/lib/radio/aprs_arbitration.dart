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
}) {
  if (isAprsSatellite ||
      !isReceiving ||
      isTransmitting ||
      aprsChannelId < 0) {
    return false;
  }
  return channelBId == aprsChannelId &&
      channelAId != aprsChannelId &&
      currentChannelId == channelAId;
}
