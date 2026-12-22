import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/aprs/aprs_message_explainer.dart';
import 'package:htcommander/aprs/aprs_packet.dart';
import 'package:htcommander/radio/ax25_address.dart';
import 'package:htcommander/radio/ax25_packet.dart';

AX25Address address(String value) => AX25Address.parse(value)!;

AprsPacket parse(String information, {List<String> path = const []}) {
  final frame = AX25Packet.ui(
    [address('APRS'), address('K1ABC'), ...path.map(address)],
    information,
  );
  return AprsPacket.parse(frame)!;
}

void main() {
  group('plain-language APRS message explanations', () {
    test('explains a received RF message and its listed digipeater path', () {
      final packet = parse(':N0CALL   :Hello there{42', path: ['WIDE1-1', 'WIDE2-1']);
      final explanation = explainAprsMessage(packet, outgoing: false);

      expect(explanation.first, contains('K1ABC-0 sent an APRS message to N0CALL'));
      expect(explanation.join(' '), contains('addressed to N0CALL'));
      expect(explanation.join(' '), contains('Message ID 42'));
      expect(explanation.join(' '), contains('received over RF'));
      expect(explanation.join(' '), contains('WIDE1-1 → WIDE2-1'));
      expect(explanation.join(' '), contains('does not confirm which stations actually relayed'));
    });

    test('explains position reports with readable coordinates', () {
      final packet = parse('!4903.50N/07201.75W>');
      final explanation = explainAprsMessage(packet, outgoing: false).join(' ');

      expect(
        explanation,
        contains('K1ABC-0 reported its position at 49.0583, -72.0292'),
      );
    });

    test('distinguishes APRS-IS copies from radio reception', () {
      final packet = parse(':N0CALL   :Hello');
      packet.fromAprsIs = true;

      expect(
        explainAprsMessage(packet, outgoing: false).join(' '),
        contains('APRS-IS, the Internet-connected APRS network'),
      );
    });

    test('explains acknowledgments without claiming a person read the message', () {
      final packet = parse(':N0CALL   :ack42');
      final explanation = explainAprsMessage(packet, outgoing: false).join(' ');

      expect(explanation, contains('acknowledged APRS message'));
      expect(explanation, contains('message 42'));
      expect(explanation, contains('does not prove a person read it'));
    });

    test('explains rejected messages', () {
      final packet = parse(':N0CALL   :rej42');
      final explanation = explainAprsMessage(packet, outgoing: false).join(' ');

      expect(explanation, contains('rejected APRS message'));
      expect(explanation, contains('did not accept the message'));
    });

    test('explains an iGate marker without treating it as a digipeater', () {
      final packet = parse(':N0CALL   :Hello', path: ['WIDE1-1', 'qAR']);
      final explanation = explainAprsMessage(packet, outgoing: false).join(' ');

      expect(explanation, contains('An iGate (Internet gateway) passes APRS packets'));
      expect(explanation, contains('WIDE1-1'));
      expect(explanation, isNot(contains('WIDE1-1 → qAR')));
    });

    test('does not present Internet path markers as digipeaters', () {
      final packet = parse(':N0CALL   :Hello', path: ['TCPIP', 'qAR']);
      final explanation = explainAprsMessage(packet, outgoing: false).join(' ');

      expect(explanation, contains('No digipeater route is listed'));
      expect(explanation, isNot(contains('TCPIP')));
      expect(explanation, isNot(contains('qAR')));
    });
  });
}
