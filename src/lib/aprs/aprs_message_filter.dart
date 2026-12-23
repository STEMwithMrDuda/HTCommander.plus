/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/

import 'aprs_packet.dart';
import 'packet_data_type.dart';

/// Categories available in the combined APRS message feed.
enum AprsMessageFilter {
  all,
  directMessages,
  weather,
  positions,
  telemetry,
  status,
  other,
}

/// Returns whether [packet] belongs in the selected combined-feed category.
///
/// Weather takes precedence over position when a weather station includes
/// both weather readings and coordinates in the same APRS packet.
bool aprsPacketMatchesFilter(
  AprsPacket packet,
  AprsMessageFilter filter,
) {
  if (filter == AprsMessageFilter.all) return true;

  final type = packet.dataType;
  final isDirectMessage =
      type == PacketDataType.message && packet.messageData.bulletin == null;
  final isWeather = packet.weather?.hasData == true ||
      type == PacketDataType.weatherReport ||
      type == PacketDataType.peetBrosUII1 ||
      type == PacketDataType.peetBrosUII2;
  final isPosition = switch (type) {
    PacketDataType.position ||
    PacketDataType.positionTime ||
    PacketDataType.positionMsg ||
    PacketDataType.positionTimeMsg ||
    PacketDataType.micE ||
    PacketDataType.micECurrent ||
    PacketDataType.micEOld ||
    PacketDataType.tmd700 ||
    PacketDataType.object ||
    PacketDataType.item ||
    PacketDataType.rawGPSorU2K ||
    PacketDataType.maidenheadGridLoc => true,
    _ => false,
  };
  final isTelemetry = type == PacketDataType.telemetry;
  final isStatus = type == PacketDataType.status || type == PacketDataType.beacon;

  return switch (filter) {
    AprsMessageFilter.all => true,
    AprsMessageFilter.directMessages => isDirectMessage,
    AprsMessageFilter.weather => isWeather,
    AprsMessageFilter.positions => !isWeather && isPosition,
    AprsMessageFilter.telemetry => isTelemetry,
    AprsMessageFilter.status => isStatus,
    AprsMessageFilter.other =>
      !isDirectMessage && !isWeather && !isPosition && !isTelemetry && !isStatus,
  };
}
