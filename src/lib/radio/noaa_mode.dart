/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0
*/

/// True when the radio is using its reserved NOAA receive-only tuner mode.
/// Firmware reports this either as VFO A channel 254+ in Settings or as the
/// current channel ID in HtStatus, depending on the connection/update path.
bool isNoaaReceiveMode({Object? settings, Object? htStatus}) {
  if (settings is Map) {
    final channelA = settings['channelA'] ?? settings['ChannelA'];
    if (channelA is num && channelA >= 254) return true;
  }
  if (htStatus is Map) {
    final channel = htStatus['currChId'] ?? htStatus['CurrChId'];
    if (channel is num && channel >= 254) return true;
  }
  return false;
}
