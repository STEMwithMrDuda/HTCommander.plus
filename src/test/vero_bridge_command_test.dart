import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/vero_bridge_message.dart';

void main() {
  group('Plus VFO selection command', () {
    test('selecting B enables dual-channel mode only when currently disabled', () {
      final disabled = resolveVeroVfoSelection(
        'B',
        currentDoubleChannel: 0,
      );
      expect(disabled.vfoIndex, 2);
      expect(disabled.enableDualChannel, isTrue);

      final alreadyDual = resolveVeroVfoSelection(
        'B',
        currentDoubleChannel: 1,
      );
      expect(alreadyDual.vfoIndex, 2);
      expect(alreadyDual.enableDualChannel, isFalse);
    });

    test('selecting A never enables dual-channel mode', () {
      final selection = resolveVeroVfoSelection(
        'A',
        currentDoubleChannel: 0,
      );
      expect(selection.vfoIndex, 1);
      expect(selection.enableDualChannel, isFalse);
    });

    test('unknown VFO input safely defaults to A', () {
      expect(
        resolveVeroVfoSelection(
          'C',
          currentDoubleChannel: 0,
        ).vfoIndex,
        1,
      );
    });
  });

  group('Plus bridge frequency validation', () {
    test('accepts positive whole-number frequencies', () {
      expect(parseVeroBridgeFrequencyHz(146520000), 146520000);
      expect(parseVeroBridgeFrequencyHz(433500000.0), 433500000);
    });

    test('rejects missing, non-numeric, fractional, and non-positive values', () {
      for (final value in <Object?>[
        null,
        '146520000',
        146520000.5,
        0,
        -146520000,
        double.nan,
        double.infinity,
      ]) {
        expect(
          parseVeroBridgeFrequencyHz(value),
          isNull,
          reason: 'value: $value',
        );
      }
    });
  });

  group('Plus bridge power validation', () {
    test('accepts Low, Medium, and High levels', () {
      expect(parseVeroBridgePowerLevel(0), 0);
      expect(parseVeroBridgePowerLevel(1), 1);
      expect(parseVeroBridgePowerLevel(2), 2);
    });

    test('rejects unsupported or malformed levels', () {
      for (final value in <Object?>[
        null,
        '2',
        -1,
        3,
        1.5,
        double.nan,
      ]) {
        expect(
          parseVeroBridgePowerLevel(value),
          isNull,
          reason: 'value: $value',
        );
      }
    });
  });

  group('Plus bridge bounded integer validation', () {
    test('accepts whole numbers within the requested range', () {
      expect(
        parseVeroBridgeInteger(15, minimum: 0, maximum: 15),
        15,
      );
      expect(
        parseVeroBridgeInteger(0.0, minimum: 0, maximum: 15),
        0,
      );
    });

    test('rejects fractional, non-finite, and out-of-range values', () {
      for (final value in <Object?>[
        null,
        '5',
        1.5,
        -1,
        16,
        double.nan,
        double.infinity,
      ]) {
        expect(
          parseVeroBridgeInteger(value, minimum: 0, maximum: 15),
          isNull,
          reason: 'value: $value',
        );
      }
    });
  });

}
