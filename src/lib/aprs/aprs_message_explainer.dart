/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/

import 'aprs_packet.dart';
import 'message_data.dart';
import 'packet_data_type.dart';

/// Produces a short, plain-language summary of the useful information in an
/// APRS packet. Raw packet and decoded protocol details remain available
/// separately in the existing packet-details view.
List<String> explainAprsMessage(AprsPacket packet, {required bool outgoing}) {
  final details = <String>[];
  final source = outgoing ? 'You' : packet.sourceCallsignWithId;
  final destination = packet.messageData.addressee.trim();

  switch (packet.dataType) {
    case PacketDataType.message:
      final message = packet.messageData;
      if (message.msgType == MessageType.mtAck) {
        final id = message.seqId.trim();
        final idLabel = id.isEmpty ? '' : ' (ID $id)';
        details.add(
          '$source acknowledged your APRS message$idLabel; '
          'delivery is acknowledged, not a read receipt.',
        );
      } else if (message.msgType == MessageType.mtRej) {
        final id = message.seqId.trim();
        details.add(
          '$source rejected your APRS message'
          '${id.isEmpty ? '.' : ' (ID $id).'}',
        );
      } else if (message.bulletin != null) {
        details.add(
          '$source posted an APRS ${message.bulletin!.kind.name} for ${message.addressee}.',
        );
      } else {
        final recipient = destination.isEmpty ? 'an APRS recipient' : destination;
        final body = message.msgText.trim();
        details.add(
          outgoing
              ? 'You sent a message to $recipient${body.isEmpty ? '.' : ': $body'}'
              : '$source sent a message to $recipient${body.isEmpty ? '.' : ': $body'}',
        );
        final id = message.seqId.trim();
        if (id.isNotEmpty) details.add('Message ID: $id.');
        if (message.msgType == MessageType.mtNWS) {
          details.add('This is a National Weather Service message.');
        } else if (message.msgType == MessageType.mtAutoAnswer) {
          details.add('This is an automatic reply.');
        }
      }
      break;
    case PacketDataType.position:
    case PacketDataType.positionMsg:
    case PacketDataType.positionTime:
    case PacketDataType.positionTimeMsg:
      final position = packet.position;
      if (position.isValid()) {
        final lat = position.coordinateSet.latitude.value.toStringAsFixed(4);
        final lon = position.coordinateSet.longitude.value.toStringAsFixed(4);
        details.add('$source reported its position: $lat, $lon.');
      } else {
        details.add('$source sent a position report without usable coordinates.');
      }
      break;
    case PacketDataType.weatherReport:
      final weather = packet.weather;
      details.add(weather != null && weather.hasData
          ? '$source sent a weather report: ${weather.toReadableString()}'
          : '$source sent an APRS weather report.');
      break;
    case PacketDataType.status:
      final status = packet.comment.isNotEmpty
          ? packet.comment
          : packet.informationField;
      details.add(status.isEmpty
          ? '$source sent a station status update.'
          : '$source station status: $status');
      break;
    case PacketDataType.telemetry:
      details.add('$source sent equipment telemetry readings.');
      break;
    default:
      details.add('$source sent an APRS ${_dataTypeLabel(packet.dataType).toLowerCase()} packet.');
      break;
  }

  details.add(
    outgoing
        ? (packet.fromAprsIs
            ? 'Sent through APRS-IS (Internet).'
            : 'Sent over radio (RF).')
        : (packet.fromAprsIs
            ? 'Received through APRS-IS (Internet).'
            : 'Received over radio (RF).'),
  );

  if (packet.hasInternetPath) {
    details.add('An Internet gateway (iGate) was involved.');
  }

  final addresses = packet.packet?.addresses ?? const [];
  final path = addresses.length > 2
      ? addresses.skip(2).map((address) => address.toString()).toList()
      : <String>[];
  final usefulPath = path.where((hop) {
    final upper = hop.toUpperCase();
    return upper != 'TCPIP' &&
        upper != 'TCPXX' &&
        !RegExp(r'^QA[A-Z]$').hasMatch(upper);
  }).toList();
  if (usefulPath.isNotEmpty) {
    details.add('Listed radio relay path (digipeaters): ${usefulPath.join(' → ')}.');
  }

  return details;
}

String _dataTypeLabel(PacketDataType type) {
  final name = type.name;
  final buffer = StringBuffer();
  for (var i = 0; i < name.length; i++) {
    final character = name[i];
    if (i == 0) {
      buffer.write(character.toUpperCase());
    } else if (character == character.toUpperCase() &&
        character != character.toLowerCase()) {
      buffer
        ..write(' ')
        ..write(character);
    } else {
      buffer.write(character);
    }
  }
  return buffer.toString();
}
