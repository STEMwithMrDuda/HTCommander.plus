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


/// Whether Settings and Channels are complete enough to interpret a B readback.
/// A missing or not-yet-indexable channel list is startup state, not a user edit.
bool isAprsBModeReadbackReady({
  required bool channelsAvailable,
  required int channelCount,
  required int channelBIndex,
}) =>
    channelsAvailable &&
    channelCount > 0 &&
    channelBIndex >= 0 &&
    channelBIndex < channelCount;

/// True while the radio still reports the previous B assignment after Plus
/// has requested APRS-on-B. This is a transient readback state, not a manual
/// override of the APRS assignment.
bool isAprsBModeAssignmentPending({
  required int? expectedBIndex,
  required int? previousBIndex,
  required int currentBIndex,
}) =>
    expectedBIndex != null &&
    previousBIndex != null &&
    currentBIndex == previousBIndex;


/// APRS-on-B must leave the voice VFO selected while keeping dual-channel
/// mode enabled. Values other than 1 represent B, C, or single-channel off.
bool needsAprsBVoiceVfoSelection(int currentDoubleChannel) =>
    currentDoubleChannel != 1;
