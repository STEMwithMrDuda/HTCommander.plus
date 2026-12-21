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
  group('Plus microphone gain validation', () {
    test('accepts finite gain multipliers from 1× through 8×', () {
      expect(parseVeroBridgeMicrophoneGain(1), 1.0);
      expect(parseVeroBridgeMicrophoneGain(2.5), 2.5);
      expect(parseVeroBridgeMicrophoneGain(8), 8.0);
    });

    test('rejects malformed and out-of-range microphone gain values', () {
      for (final value in <Object?>[
        null, '2', 0, 0.9, 8.1, double.nan, double.infinity,
      ]) {
        expect(parseVeroBridgeMicrophoneGain(value), isNull,
            reason: 'value: $value');
      }
    });
  });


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


  group('Plus channel-load command validation', () {
    const channels = <VeroBridgeChannel>[
      VeroBridgeChannel(channelId: 41, name: 'Local Repeater'),
      VeroBridgeChannel(channelId: 72, name: ' aPrS '),
    ];

    test('resolves channel ID to the channel-list index for A', () {
      final result = resolveVeroChannelLoad(
        requestedChannelId: 41,
        requestedVfo: 'A',
        channels: channels,
        currentDoubleChannel: 0,
      );
      expect(result.isValid, isTrue);
      expect(result.channelIndex, 0);
      expect(result.vfoIndex, 1);
      expect(result.dualChannel, isNull);
      expect(result.disableAprsMode, isFalse);
    });

    test('loads APRS only into B and selects B dual-channel mode', () {
      final result = resolveVeroChannelLoad(
        requestedChannelId: 72,
        requestedVfo: 'B',
        channels: channels,
        currentDoubleChannel: 0,
      );
      expect(result.isValid, isTrue);
      expect(result.channelIndex, 1);
      expect(result.vfoIndex, 2);
      expect(result.dualChannel, 2);
      expect(result.disableAprsMode, isFalse);
    });

    test('rejects loading APRS into A', () {
      final result = resolveVeroChannelLoad(
        requestedChannelId: 72,
        requestedVfo: 'A',
        channels: channels,
        currentDoubleChannel: 2,
      );
      expect(result.isValid, isFalse);
      expect(result.error, VeroChannelLoadError.aprsReservedForB);
    });

    test('loading a normal channel into B exits APRS mode', () {
      final result = resolveVeroChannelLoad(
        requestedChannelId: 41,
        requestedVfo: 'B',
        channels: channels,
        currentDoubleChannel: 1,
      );
      expect(result.isValid, isTrue);
      expect(result.channelIndex, 0);
      expect(result.dualChannel, 2);
      expect(result.disableAprsMode, isTrue);
    });

    test('rejects channel IDs that are no longer in the list', () {
      final result = resolveVeroChannelLoad(
        requestedChannelId: 999,
        requestedVfo: 'B',
        channels: channels,
        currentDoubleChannel: 0,
      );
      expect(result.isValid, isFalse);
      expect(result.error, VeroChannelLoadError.channelUnavailable);
    });
  });

}
