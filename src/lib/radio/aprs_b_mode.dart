/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0
*/

import 'radio_models.dart';

/// Finds the saved APRS memory without allowing the active A voice memory to
/// be selected as the APRS destination. The returned value is the channel-list
/// index expected by RadioSettings, not the channel's channelId.
int? findAprsMemoryIndex(
  List<RadioChannelInfo> channels, {
  int? excludedChannelId,
}) {
  final index = channels.indexWhere(
    (channel) =>
        channel.channelId != excludedChannelId &&
        channel.name.trim().toUpperCase() == 'APRS',
  );
  return index < 0 ? null : index;
}

/// A saved B assignment may be restored only while the channel Plus installed
/// for APRS is still the channel currently occupying B.
bool canRestoreAprsBBackup({
  required int? currentBChannelId,
  required int aprsChannelId,
}) =>
    currentBChannelId != null && currentBChannelId == aprsChannelId;
