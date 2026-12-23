import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/aprs/aprs_message_filter.dart';
import 'package:htcommander/aprs/aprs_packet.dart';
import 'package:htcommander/radio/ax25_address.dart';
import 'package:htcommander/radio/ax25_packet.dart';

AX25Address address(String value) => AX25Address.parse(value)!;

AprsPacket parse(String information, {bool fromAprsIs = false}) {
  final frame = AX25Packet.ui(
    [address('APRS'), address('K1ABC')],
    information,
  );
  final packet = AprsPacket.parse(frame)!;
  packet.fromAprsIs = fromAprsIs;
  return packet;
}

void main() {
  group('APRS message category filters', () {
    test('All includes every packet', () {
      expect(aprsPacketMatchesFilter(parse('?APRS?'), AprsMessageFilter.all), isTrue);
    });

    test('direct messages include normal APRS messages', () {
      final packet = parse(':N0CALL   :Hello there{42');
      expect(aprsPacketMatchesFilter(packet, AprsMessageFilter.directMessages), isTrue);
    });

    test('WXBOT requests are classified as weather', () {
      final packet = parse(':WXBOT    :WX request{42');
      expect(aprsPacketMatchesFilter(packet, AprsMessageFilter.weather), isTrue);
      expect(aprsPacketMatchesFilter(packet, AprsMessageFilter.directMessages), isFalse);
    });

    test('messages from WXBOT are classified as weather', () {
      final packet = parse(':K1ABC    :Current conditions{43');
      expect(aprsPacketMatchesFilter(packet, AprsMessageFilter.weather, senderCallsign: 'WXBOT'), isTrue);
    });

    test('valid weather reports are classified as weather', () {
      final packet = parse('_c180s010g020t050');
      expect(packet.weather?.hasData, isTrue);
      expect(aprsPacketMatchesFilter(packet, AprsMessageFilter.weather), isTrue);
      expect(aprsPacketMatchesFilter(packet, AprsMessageFilter.other), isFalse);
    });

    test('position reports are classified as positions', () {
      expect(aprsPacketMatchesFilter(parse('!4903.50N/07201.75W>'), AprsMessageFilter.positions), isTrue);
    });

    test('telemetry is kept separate from other packet types', () {
      final packet = parse('T#001,111,222,333,444,555,00000000');
      expect(aprsPacketMatchesFilter(packet, AprsMessageFilter.telemetry), isTrue);
      expect(aprsPacketMatchesFilter(packet, AprsMessageFilter.other), isFalse);
    });

    test('station status is classified separately', () {
      expect(aprsPacketMatchesFilter(parse('>Station status'), AprsMessageFilter.status), isTrue);
    });

    test('unclassified packet types appear under Other', () {
      expect(aprsPacketMatchesFilter(parse('?APRS?'), AprsMessageFilter.other), isTrue);
    });
  });

  group('APRS source filters', () {
    test('Both includes RF and Internet packets', () {
      expect(aprsPacketMatchesSource(parse('>RF'), AprsSourceFilter.both), isTrue);
      expect(aprsPacketMatchesSource(parse('>IS', fromAprsIs: true), AprsSourceFilter.both), isTrue);
    });

    test('RF and Internet can be selected independently', () {
      final rf = parse('>RF');
      final internet = parse('>IS', fromAprsIs: true);
      expect(aprsPacketMatchesSource(rf, AprsSourceFilter.rf), isTrue);
      expect(aprsPacketMatchesSource(internet, AprsSourceFilter.rf), isFalse);
      expect(aprsPacketMatchesSource(rf, AprsSourceFilter.internet), isFalse);
      expect(aprsPacketMatchesSource(internet, AprsSourceFilter.internet), isTrue);
    });
  });
}
