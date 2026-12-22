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
