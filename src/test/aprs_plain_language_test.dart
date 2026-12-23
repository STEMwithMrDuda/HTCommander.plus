import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/aprs/aprs_message_templates.dart';
import 'package:htcommander/aprs/aprs_outbox.dart';
import 'package:htcommander/aprs/aprs_packet.dart';
import 'package:htcommander/aprs/aprs_plain_language.dart';
import 'package:htcommander/radio/ax25_address.dart';
import 'package:htcommander/radio/ax25_packet.dart';

void main() {
  AX25Packet messageFrame({
    String text = 'Hello there',
    String destination = 'N0CALL',
    List<String> path = const ['WIDE1-1', 'WIDE2-1'],
  }) {
    final addresses = [
      AX25Address.parse('APRS')!,
      AX25Address.parse('K1ABC')!,
      for (final hop in path) AX25Address.parse(hop)!,
    ];
    return AX25Packet.ui(
      addresses,
      ':${destination.padRight(9)}:$text{42',
    );
  }

  test('explains a personal message, recipient, message id and relay path', () {
    final packet = AprsPacket.parse(messageFrame())!;
    final text = AprsPlainLanguage.explain(
      packet: packet,
      sent: false,
      senderCallsign: 'K1ABC',
    );

    expect(text, contains('personal APRS text message from K1ABC'));
    expect(text, contains('Recipient: N0CALL.'));
    expect(text, contains('Message: “Hello there”'));
    expect(text, contains('Message reference: 42'));
    expect(text, contains('WIDE1-1 → WIDE2-1'));
    expect(text, contains('digipeaters'));
  });

  test('explains APRS-IS source and recipient acknowledgement status', () {
    final packet = AprsPacket.parse(messageFrame(path: const []))!
      ..fromAprsIs = true;
    final text = AprsPlainLanguage.explain(
      packet: packet,
      sent: true,
      senderCallsign: 'N0CALL',
      delivery: AprsDelivery.delivered,
    );

    expect(text, contains('personal APRS text message to N0CALL'));
    expect(text, contains('APRS-IS'));
    expect(text, contains('acknowledged by the recipient'));
  });

  test('explains acknowledgement and rejection packets', () {
    final ack = AprsPacket.parse(messageFrame(text: 'ack42'))!;
    final rejection = AprsPacket.parse(messageFrame(text: 'rej42'))!;

    expect(
      AprsPlainLanguage.explain(
        packet: ack,
        sent: false,
        senderCallsign: 'K1ABC',
      ),
      contains('automatic acknowledgement'),
    );
    expect(
      AprsPlainLanguage.explain(
        packet: rejection,
        sent: false,
        senderCallsign: 'K1ABC',
      ),
      contains('automatic rejection'),
    );
  });

  test('provides editable, non-transmitting message starters', () {
    expect(AprsMessageTemplate.standard, isNotEmpty);
    expect(
      AprsMessageTemplate.standard.map((template) => template.title).toSet(),
      hasLength(AprsMessageTemplate.standard.length),
    );
    expect(
      AprsMessageTemplate.standard.any(
        (template) => template.message.contains('[location]'),
      ),
      isTrue,
    );
  });
}
