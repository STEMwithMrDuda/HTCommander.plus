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

/// RF/APRS-IS source selection for the combined APRS feed.
enum AprsSourceFilter { both, rf, internet }

/// Returns whether [packet] belongs in the selected source view.
bool aprsPacketMatchesSource(AprsPacket packet, AprsSourceFilter filter) =>
    switch (filter) {
      AprsSourceFilter.both => true,
      AprsSourceFilter.rf => !packet.fromAprsIs,
      AprsSourceFilter.internet => packet.fromAprsIs,
    };

/// Returns whether [packet] belongs in the selected combined-feed category.
///
/// WXBOT traffic is weather-related in both directions: a message addressed
/// to WXBOT is a weather request, and a message from WXBOT is a weather reply
/// or report. Weather takes precedence over position when a weather station
/// includes both weather readings and coordinates in the same APRS packet.
bool aprsPacketMatchesFilter(
  AprsPacket packet,
  AprsMessageFilter filter, {
  String? senderCallsign,
}) {
  if (filter == AprsMessageFilter.all) return true;

  final type = packet.dataType;
  final addressee = packet.messageData.addressee.trim().toUpperCase();
  final sender = senderCallsign?.trim().toUpperCase();
  final isWxBotMessage = type == PacketDataType.message &&
      packet.messageData.bulletin == null &&
      (addressee == 'WXBOT' || sender == 'WXBOT');
  final isDirectMessage =
      type == PacketDataType.message && packet.messageData.bulletin == null;
  final isWeather = isWxBotMessage ||
      packet.weather?.hasData == true ||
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
    AprsMessageFilter.directMessages => isDirectMessage && !isWxBotMessage,
    AprsMessageFilter.weather => isWeather,
    AprsMessageFilter.positions => !isWeather && isPosition,
    AprsMessageFilter.telemetry => isTelemetry,
    AprsMessageFilter.status => isStatus,
    AprsMessageFilter.other =>
      !isDirectMessage && !isWeather && !isPosition && !isTelemetry && !isStatus,
  };
}
