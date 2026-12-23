/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/

import 'aprs_outbox.dart';
import 'aprs_packet.dart';
import 'packet_data_type.dart';
import 'message_data.dart';
import '../radio/ax25_packet.dart';

/// Produces a concise explanation of an APRS packet without hiding its
/// protocol details. The raw fields remain available in the packet details.
class AprsPlainLanguage {
  static String explain({
    required AprsPacket packet,
    required bool sent,
    required String senderCallsign,
    AprsDelivery? delivery,
  }) {
    final explanation = <String>[];
    final message = packet.messageData;
    final addressee = message.addressee.trim();

    if (packet.dataType == PacketDataType.message) {
      switch (message.msgType) {
        case MessageType.mtAck:
          explanation.add(
            'This is an automatic acknowledgement from $senderCallsign. '
            'It confirms receipt of APRS message ${message.seqId}.',
          );
          break;
        case MessageType.mtRej:
          explanation.add(
            'This is an automatic rejection from $senderCallsign for '
            'APRS message ${message.seqId}. The recipient did not accept it.',
          );
          break;
        case MessageType.mtBulletin:
          explanation.add(
            'This is a public APRS bulletin from $senderCallsign, not a '
            'private one-to-one message.',
          );
          break;
        case MessageType.mtAnnouncement:
          explanation.add(
            'This is a public APRS announcement from $senderCallsign, '
            'not a private one-to-one message.',
          );
          break;
        case MessageType.mtNWS:
          explanation.add(
            'This is a National Weather Service message carried over APRS.',
          );
          break;
        case MessageType.mtAutoAnswer:
          explanation.add(
            'This appears to be an automatic reply from $senderCallsign.',
          );
          break;
        case MessageType.mtUnknown:
        case MessageType.mtGeneral:
          final direction = sent ? 'to' : 'from';
          final peer = sent ? addressee : senderCallsign;
          explanation.add(
            'This is a personal APRS text message $direction $peer.',
          );
          break;
      }
      if (addressee.isNotEmpty &&
          message.msgType != MessageType.mtBulletin &&
          message.msgType != MessageType.mtAnnouncement) {
        explanation.add('Recipient: $addressee.');
      }
      if (message.msgText.trim().isNotEmpty) {
        explanation.add('Message: “${message.msgText.trim()}”');
      }
      if (message.seqId.isNotEmpty &&
          message.msgType != MessageType.mtAck &&
          message.msgType != MessageType.mtRej) {
        explanation.add(
          'Message reference: ${message.seqId}. APRS uses this number to '
          'match acknowledgements and retransmissions to this message.',
        );
      }
      if (sent && delivery != null) {
        explanation.add(_deliveryExplanation(delivery));
      }
    } else if (packet.weather != null && packet.weather!.hasData) {
      explanation.add(
        'This is a weather observation reported by $senderCallsign. '
        'The decoded measurements are shown below.',
      );
      final readable = packet.weather!.toReadableString();
      if (readable.isNotEmpty) explanation.add(readable);
      if (packet.position.isValid()) {
        final p = packet.position;
        explanation.add(
          'Station location: ${p.coordinateSet.latitude.value.toStringAsFixed(5)}, '
          '${p.coordinateSet.longitude.value.toStringAsFixed(5)}.',
        );
      }
    } else if (packet.position.isValid()) {
      explanation.add(
        'This is a location report from $senderCallsign. '
        'The station is sharing its reported position and any available '
        'movement or altitude information.',
      );
      final position = packet.position;
      final lat = position.coordinateSet.latitude.value;
      final lon = position.coordinateSet.longitude.value;
      if (lat != 0 || lon != 0) {
        explanation.add(
          'Reported coordinates: ${lat.toStringAsFixed(5)}, '
          '${lon.toStringAsFixed(5)}.',
        );
      }
      if (position.course != 0) {
        explanation.add('Reported course: ${position.course} degrees.');
      }
      if (position.speed != 0) {
        final mph = (position.speed * 1.15078).round();
        explanation.add('Reported speed: ${position.speed} knots (about $mph mph).');
      }
      if (position.altitude != 0) {
        explanation.add('Reported altitude: ${position.altitude} feet.');
      }
      if (const [
        PacketDataType.micE,
        PacketDataType.micECurrent,
        PacketDataType.micEOld,
        PacketDataType.tmd700,
      ].contains(packet.dataType)) {
        explanation.add(
          'The position is encoded using Mic-E, a compact APRS format that '
          'combines location and status information in one packet.',
        );
      }
      if (packet.dataType == PacketDataType.object ||
          packet.dataType == PacketDataType.item) {
        explanation.add('This report also identifies a named APRS map object or item.');
      }
      if (packet.telemetry != null && packet.telemetry!.hasData) {
        final values = packet.telemetry!.analog
            .asMap()
            .entries
            .map((entry) => 'Channel ${entry.key + 1}: ${entry.value}')
            .join(', ');
        explanation.add(
          'This position packet also carries telemetry readings: $values. '
          'Channel names and units depend on definitions published by the station.',
        );
      }
    } else {
      switch (packet.dataType) {
        case PacketDataType.status:
          explanation.add(
            'This is a station status update from $senderCallsign. '
            'It usually contains a short note about the station or operator.',
          );
          if (packet.informationField.isNotEmpty) {
            explanation.add('Status: ${packet.informationField}');
          }
          break;
        case PacketDataType.telemetry:
          explanation.add(
            'This is a telemetry report from $senderCallsign. It contains '
            'numeric sensor or equipment readings. Channel names and units '
            'depend on definitions published by that station.',
          );
          if (packet.telemetry != null && packet.telemetry!.hasData) {
            final values = packet.telemetry!.analog
                .asMap()
                .entries
                .map((entry) => 'Channel ${entry.key + 1}: ${entry.value}')
                .join(', ');
            if (values.isNotEmpty) explanation.add(values);
          }
          break;
        case PacketDataType.object:
        case PacketDataType.item:
          explanation.add(
            'This packet reports a named APRS map object or item. '
            'Its position and symbol describe where that object was reported.',
          );
          break;
        case PacketDataType.micE:
        case PacketDataType.micECurrent:
        case PacketDataType.micEOld:
        case PacketDataType.tmd700:
          explanation.add(
            'This is a Mic-E position/status report. Mic-E is a compact APRS '
            'format that encodes location and status information together.',
          );
          break;
        case PacketDataType.query:
          explanation.add(
            'This is an APRS query asking other stations or services for '
            'information.',
          );
          break;
        case PacketDataType.beacon:
          explanation.add(
            'This is an APRS beacon from $senderCallsign. Beacons announce '
            'that a station is active; additional details may be in the raw data.',
          );
          break;
        default:
          explanation.add(
            'This is an APRS ${packet.dataType.name} packet from '
            '$senderCallsign. Its decoded protocol fields are listed below.',
          );
      }
      if (packet.comment.trim().isNotEmpty) {
        explanation.add('Station comment: ${packet.comment.trim()}');
      }
    }

    final ax25 = packet.packet;
    if (ax25 != null && ax25.addresses.length > 2) {
      final path = ax25.addresses.skip(2).map((address) => address.toString()).join(' → ');
      explanation.add(
        'Relay path listed in the packet: $path. Entries here may be '
        'digipeaters (stations that repeat packets to extend radio range) or '
        'gateway/path markers. A listed path does not by itself prove that '
        'every station repeated this packet.',
      );
    }

    if (packet.fromAprsIs) {
      explanation.add(
        'This copy came from APRS-IS, the internet-connected APRS network. '
        'It arrived through the internet feed, not necessarily directly over '
        'your radio. An iGate is a station that passes APRS packets between '
        'radio and the internet.',
      );
    } else if (packet.hasInternetPath) {
      explanation.add(
        'The route contains an APRS-IS internet marker. An iGate is a station '
        'that passes APRS traffic between radio and the internet.',
      );
    }

    final originalSource = packet.thirdPartySourceCallsign?.stationCallsign;
    if (originalSource != null && originalSource.isNotEmpty) {
      explanation.add(
        'This packet was carried inside a third-party frame. The embedded '
        'packet identifies $originalSource as the original sender; the outer '
        'radio frame identifies the station that forwarded it (often an iGate '
        'when radio and internet traffic are being bridged).',
      );
    }

    final ax25Packet = packet.packet;
    if (ax25Packet?.authState == AuthState.success) {
      explanation.add('The packet authentication check succeeded.');
    } else if (ax25Packet?.authState == AuthState.failed) {
      explanation.add('The packet authentication check failed.');
    }

    return explanation.join('\n\n');
  }

  static String _deliveryExplanation(AprsDelivery delivery) {
    return switch (delivery) {
      AprsDelivery.queued =>
        'Delivery status: waiting in the send queue; it has not been confirmed yet.',
      AprsDelivery.sent =>
        'Delivery status: transmitted; waiting for the recipient to acknowledge it.',
      AprsDelivery.digipeated =>
        'Delivery status: a digipeater repeated the packet. This confirms a relay heard it, but does not confirm the recipient received it.',
      AprsDelivery.delivered =>
        'Delivery status: acknowledged by the recipient. The recipient sent the matching APRS acknowledgement.',
      AprsDelivery.rejected =>
        'Delivery status: the recipient rejected the message.',
      AprsDelivery.failed =>
        'Delivery status: sending failed; the message was not confirmed delivered.',
      AprsDelivery.paused =>
        'Delivery status: paused. Sending can be resumed from the outbox.',
      AprsDelivery.stopped =>
        'Delivery status: stopped before delivery was confirmed.',
    };
  }
}
