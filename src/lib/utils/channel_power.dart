/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/

import '../radio/radio_models.dart';

/// Returns the radio's configured channel transmit-power level.
String channelPowerLabel(
  RadioChannelInfo channel, {
  bool supportsMediumPower = true,
}) {
  if (channel.txAtMaxPower) return 'H';
  if (channel.txAtMedPower && supportsMediumPower) return 'M';
  return 'L';
}

/// Advances High → Medium → Low → High using the channel's native power flags.
///
/// Channels with fixed transmit power are returned unchanged.
RadioChannelInfo cycleChannelPower(
  RadioChannelInfo channel, {
  bool supportsMediumPower = true,
}) {
  if (channel.fixedTxPower) return channel;
  if (!supportsMediumPower) {
    return channel.copyWith(
      txAtMaxPower: !channel.txAtMaxPower,
      txAtMedPower: false,
    );
  }
  if (channel.txAtMaxPower) {
    return channel.copyWith(txAtMaxPower: false, txAtMedPower: true);
  }
  if (channel.txAtMedPower) {
    return channel.copyWith(txAtMaxPower: false, txAtMedPower: false);
  }
  return channel.copyWith(txAtMaxPower: true, txAtMedPower: false);
}
