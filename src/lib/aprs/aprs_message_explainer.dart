/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/

import 'aprs_packet.dart';
import 'message_data.dart';
import 'packet_data_type.dart';

/// Turns parsed APRS message metadata into a short, plain-language explanation.
///
/// This describes only information present in the packet. A listed digipeater
/// path is not proof that every listed station retransmitted the frame.
List<String> explainAprsMessage(AprsPacket packet, {required bool outgoing}) {
  final details = <String>[];
  final source = packet.sourceCallsignWithId.trim();
  final destination = packet.messageData.addressee.trim();
  final type = packet.messageData.msgType;

  if (type == MessageType.mtAck) {
    final id = packet.messageData.seqId.trim();
    details.add(
      'This is an acknowledgment from $source${id.isEmpty ? '' : ' for message $id'}. '
      'It confirms the receiving station acknowledged the APRS message; it does not prove a person read it.',
    );
  } else if (type == MessageType.mtRej) {
    final id = packet.messageData.seqId.trim();
    details.add(
      'This is a rejection from $source${id.isEmpty ? '' : ' for message $id'}. '
      'The receiving station did not accept the message.',
    );
  } else {
    final direction = outgoing ? 'You sent' : 'You received';
    final kind = switch (type) {
      MessageType.mtBulletin => ' an APRS bulletin',
      MessageType.mtAnnouncement => ' an APRS announcement',
      MessageType.mtNWS => ' a National Weather Service message',
      MessageType.mtAutoAnswer => ' an automatic reply',
      _ => ' an APRS message',
    };
    final route = outgoing ? 'to' : 'from';
    final peer = outgoing ? destination : source;
    details.add('$direction$kind $route $peer.');
    if (destination.isNotEmpty) {
      details.add('The packet is addressed to $destination.');
    }
    final id = packet.messageData.seqId.trim();
    if (id.isNotEmpty) {
      details.add(
        'Message ID $id lets APRS stations match delivery acknowledgments to this message.',
      );
    }
  }

  if (packet.fromAprsIs) {
    details.add(outgoing
        ? 'This copy was sent through APRS-IS, the Internet-connected APRS network.'
        : 'This copy arrived through APRS-IS, the Internet-connected APRS network, rather than directly over your radio.');
  } else {
    details.add(outgoing
        ? 'This copy was transmitted over RF (radio).'
        : 'This copy was received over RF (radio).');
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
