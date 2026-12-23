import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/radio_models.dart';
import 'package:htcommander/utils/channel_power.dart';

void main() {
  group('channel transmit power', () {
    test('cycles High → Medium → Low → High', () {
      var channel = RadioChannelInfo(
        channelId: 4,
        txAtMaxPower: true,
        txAtMedPower: false,
      );

      expect(channelPowerLabel(channel), 'H');
      channel = cycleChannelPower(channel);
      expect(channelPowerLabel(channel), 'M');
      expect(channel.txAtMaxPower, isFalse);
      expect(channel.txAtMedPower, isTrue);

      channel = cycleChannelPower(channel);
      expect(channelPowerLabel(channel), 'L');
      expect(channel.txAtMaxPower, isFalse);
      expect(channel.txAtMedPower, isFalse);

      channel = cycleChannelPower(channel);
      expect(channelPowerLabel(channel), 'H');
      expect(channel.txAtMaxPower, isTrue);
      expect(channel.txAtMedPower, isFalse);
    });

    test('skips Medium on radios that do not support it', () {
      final high = RadioChannelInfo(
        channelId: 8,
        txAtMaxPower: true,
        txAtMedPower: false,
      );
      final low = cycleChannelPower(high, supportsMediumPower: false);

      expect(channelPowerLabel(low, supportsMediumPower: false), 'L');
      expect(
        channelPowerLabel(
          cycleChannelPower(low, supportsMediumPower: false),
          supportsMediumPower: false,
        ),
        'H',
      );
    });

    test('does not label unsupported Medium power as available', () {
      final medium = RadioChannelInfo(
        channelId: 9,
        txAtMaxPower: false,
        txAtMedPower: true,
      );

      expect(
        channelPowerLabel(medium, supportsMediumPower: false),
        'L',
      );
    });

    test('preserves power flags in the radio channel byte format', () {
      final channel = RadioChannelInfo(
        channelId: 12,
        txFreq: 146520000,
        rxFreq: 146520000,
        txAtMaxPower: false,
        txAtMedPower: true,
      );
      final frame = Uint8List(30)..setRange(5, 30, channel.toByteArray());
      final decoded = RadioChannelInfo.fromBytes(frame);

      expect(decoded.txAtMaxPower, isFalse);
      expect(decoded.txAtMedPower, isTrue);
      expect(channelPowerLabel(decoded), 'M');
    });

    test('does not alter channels with fixed transmit power', () {
      final channel = RadioChannelInfo(
        channelId: 7,
        txAtMaxPower: false,
        txAtMedPower: true,
        fixedTxPower: true,
      );

      final next = cycleChannelPower(channel);

      expect(next.txAtMaxPower, isFalse);
      expect(next.txAtMedPower, isTrue);
      expect(channelPowerLabel(next), 'M');
    });
  });
}
