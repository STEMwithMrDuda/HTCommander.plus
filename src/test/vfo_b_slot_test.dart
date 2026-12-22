import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/radio_models.dart';

void main() {
  group('VFO B memory slot selection', () {
    test('reuses an existing B VFO slot when it differs from A', () {
      expect(
        selectVfoBChannelSlot(channelCount: 128, channelA: 2, channelB: 252),
        252,
      );
    });

    test('uses slot 253 when A is not using it', () {
      expect(
        selectVfoBChannelSlot(channelCount: 128, channelA: 252, channelB: 5),
        253,
      );
      expect(
        selectVfoBChannelSlot(channelCount: 128, channelA: 1, channelB: 5),
        253,
      );
    });

    test('uses slot 252 when A already occupies slot 253', () {
      expect(
        selectVfoBChannelSlot(channelCount: 128, channelA: 253, channelB: 5),
        252,
      );
    });

    test('does not reuse A slot when A and B point to the same VFO slot', () {
      expect(
        selectVfoBChannelSlot(channelCount: 128, channelA: 252, channelB: 252),
        253,
      );
    });

    test('skips hidden slots already known to contain VFO data', () {
      expect(
        selectVfoBChannelSlot(
          channelCount: 128,
          channelA: 1,
          channelB: 5,
          knownVfoSlots: [253, 252],
        ),
        251,
      );
    });

    test('returns null when every hidden VFO slot is already known', () {
      expect(
        selectVfoBChannelSlot(
          channelCount: 252,
          channelA: 1,
          channelB: 2,
          knownVfoSlots: [252, 253],
        ),
        isNull,
      );
    });

    test('returns null when the radio has no hidden VFO slots', () {
      expect(
        selectVfoBChannelSlot(channelCount: 254, channelA: 1, channelB: 2),
        isNull,
      );
    });
  });
}
