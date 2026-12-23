import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/aprs/aprs_message_filter.dart';
import 'package:htcommander/aprs/aprs_packet.dart';
import 'package:htcommander/radio/ax25_address.dart';
import 'package:htcommander/radio/ax25_packet.dart';

AX25Address address(String value) => AX25Address.parse(value)!;

AprsPacket parse(String information) {
  final frame = AX25Packet.ui(
    [address('APRS'), address('K1ABC')],
    information,
  );
  return AprsPacket.parse(frame)!;
}

void main() {
  group('APRS message category filters', () {
    test('All includes every packet', () {
      expect(
        aprsPacketMatchesFilter(parse('?APRS?'), AprsMessageFilter.all),
        isTrue,
      );
    });

    test('direct messages include normal APRS messages', () {
      final packet = parse(':N0CALL   :Hello there{42');
      expect(
        aprsPacketMatchesFilter(packet, AprsMessageFilter.directMessages),
        isTrue,
      );
    });

    test('weather reports are classified as weather', () {
      final packet = parse('_');
      expect(
        aprsPacketMatchesFilter(packet, AprsMessageFilter.weather),
        isTrue,
      );
      expect(
        aprsPacketMatchesFilter(packet, AprsMessageFilter.other),
        isFalse,
      );
    });

    test('position reports are classified as positions', () {
      final packet = parse('!4903.50N/07201.75W>');
      expect(
        aprsPacketMatchesFilter(packet, AprsMessageFilter.positions),
        isTrue,
      );
    });

    test('telemetry is kept separate from other packet types', () {
      final packet = parse('T#001,111,222,333,444,555,00000000');
      expect(
        aprsPacketMatchesFilter(packet, AprsMessageFilter.telemetry),
        isTrue,
      );
      expect(
        aprsPacketMatchesFilter(packet, AprsMessageFilter.other),
        isFalse,
      );
    });

    test('station status is classified separately', () {
      final packet = parse('>Station status');
      expect(
        aprsPacketMatchesFilter(packet, AprsMessageFilter.status),
        isTrue,
      );
    });

    test('unclassified packet types appear under Other', () {
      final packet = parse('?APRS?');
      expect(
        aprsPacketMatchesFilter(packet, AprsMessageFilter.other),
        isTrue,
      );
    });
  });
}
