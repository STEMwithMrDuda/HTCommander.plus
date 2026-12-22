/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/

import 'aprs_packet.dart';
import 'message_data.dart';
import 'packet_data_type.dart';

/// Turns parsed APRS packet metadata into a short, plain-language explanation.
///
/// This describes only information present in the packet. A listed digipeater
/// path is not proof that every listed station retransmitted the frame.
List<String> explainAprsMessage(AprsPacket packet, {required bool outgoing}) {
  final details = <String>[];
  final source = outgoing ? 'Your station' : packet.sourceCallsignWithId;
  final destination = packet.messageData.addressee.trim();
  final transport = packet.fromAprsIs
      ? (outgoing
            ? 'This copy was sent through APRS-IS, the Internet-connected APRS network.'
            : 'This copy arrived through APRS-IS, the Internet-connected APRS network, rather than directly over your radio.')
      : (outgoing
            ? 'This copy was transmitted over RF (radio).'
            : 'This copy was received over RF (radio).');

  switch (packet.dataType) {
    case PacketDataType.message:
      final message = packet.messageData;
      if (message.msgType == MessageType.mtAck) {
        final id = message.seqId.trim();
        details.add(
          '$source acknowledged APRS message ${id.isEmpty ? '(ID unavailable)' : id}. '
          'An acknowledgment confirms the receiving station accepted the message at the protocol level; it does not prove a person read it.',
        );
      } else if (message.msgType == MessageType.mtRej) {
        final id = message.seqId.trim();
        details.add(
          '$source rejected APRS message ${id.isEmpty ? '(ID unavailable)' : id}. '
          'The receiving station did not accept the message.',
        );
      } else if (message.bulletin != null) {
        details.add(
          '$source published an APRS ${message.bulletin!.kind.name} for ${message.addressee}.',
        );
      } else {
        final recipient = destination.isEmpty ? 'an APRS recipient' : destination;
        final body = message.msgText.trim();
        details.add(outgoing
            ? 'You sent an APRS message to $recipient${body.isEmpty ? '.' : ': $body'}'
            : '$source sent an APRS message to $recipient${body.isEmpty ? '.' : ': $body'}');
        if (message.msgType == MessageType.mtNWS) {
          details.add('This is a National Weather Service message.');
        } else if (message.msgType == MessageType.mtAutoAnswer) {
          details.add('This is an automatic reply.');
        }
        if (destination.isNotEmpty) {
          details.add('The packet is addressed to $destination.');
        }
        final id = message.seqId.trim();
        if (id.isNotEmpty) {
          details.add(
            'Message ID $id lets APRS stations match delivery acknowledgments to this message.',
          );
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
        details.add('$source reported its position at $lat, $lon.');
      } else {
        details.add(
          '$source sent an APRS position report, but it did not contain a usable coordinate.',
        );
      }
      break;
    case PacketDataType.weatherReport:
      final weather = packet.weather;
      details.add(weather != null && weather.hasData
          ? '$source sent a weather observation: ${weather.toReadableString()}'
          : '$source sent an APRS weather report.');
      break;
    case PacketDataType.status:
      final status = packet.comment.isNotEmpty
          ? packet.comment
          : packet.informationField;
      details.add(status.isEmpty
          ? '$source sent a station status update.'
          : '$source sent this station status: $status');
      break;
    case PacketDataType.telemetry:
      details.add(
        '$source sent telemetry readings from its connected equipment.',
      );
      break;
    default:
      final label = _dataTypeLabel(packet.dataType).toLowerCase();
      final detail = packet.comment.isNotEmpty ? ' ${packet.comment}' : '';
      details.add('$source sent an APRS $label packet.$detail');
      break;
  }

  details.add(transport);

  if (packet.hasInternetPath) {
    details.add(
      'The route contains an Internet-gateway marker. An iGate (Internet gateway) passes APRS packets between radio and APRS-IS; this marker shows gateway routing was involved but does not establish the exact RF path.',
    );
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
    details.add(
      'The packet lists this digipeater route: ${usefulPath.join(' → ')}. '
      'A digipeater is a radio station that can retransmit APRS packets to extend coverage; the listed route does not confirm which stations actually relayed this copy.',
    );
  } else {
    details.add('No digipeater route is listed in this packet.');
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
