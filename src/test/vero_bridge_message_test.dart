import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/vero_bridge_message.dart';

void main() {
  group('Plus WebView bridge payload', () {
    test('decodes a valid command and preserves typed fields', () {
      expect(
        decodeVeroBridgePayload('{"action":"tune","vfo":"B","freqHz":433500000}'),
        {
          'action': 'tune',
          'vfo': 'B',
          'freqHz': 433500000,
        },
      );
    });

    test('accepts an empty object for optional/no-op messages', () {
      expect(decodeVeroBridgePayload('{}'), isEmpty);
    });

    test('rejects malformed JSON', () {
      expect(
        () => decodeVeroBridgePayload('{"action":'),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects arrays, strings, numbers, and null at the root', () {
      for (final payload in ['[]', '"tune"', '42', 'null']) {
        expect(
          () => decodeVeroBridgePayload(payload),
          throwsA(isA<FormatException>()),
          reason: 'payload: $payload',
        );
      }
    });
  });
  group('Plus WebView radio input validation', () {
    test('accepts only positive whole-number frequencies', () {
      expect(parseVeroBridgeFrequencyHz(146520000), 146520000);
      expect(parseVeroBridgeFrequencyHz(446000000.0), 446000000);
      for (final value in [
        null,
        0,
        -1,
        146.52,
        1.5,
        double.nan,
        double.infinity,
        '146520000',
      ]) {
        expect(parseVeroBridgeFrequencyHz(value), isNull, reason: '$value');
      }
    });

    test('selects A by default and B only when explicitly requested', () {
      expect(
        resolveVeroVfoSelection('A', currentDoubleChannel: 0).vfoIndex,
        1,
      );
      expect(
        resolveVeroVfoSelection('B', currentDoubleChannel: 0).vfoIndex,
        2,
      );
      expect(
        resolveVeroVfoSelection('B', currentDoubleChannel: 0).enableDualChannel,
        isTrue,
      );
      expect(
        resolveVeroVfoSelection('B', currentDoubleChannel: 2).enableDualChannel,
        isFalse,
      );
      expect(
        resolveVeroVfoSelection('unexpected', currentDoubleChannel: 2).vfoIndex,
        1,
      );
    });
    test('validates radio memory selection and protects APRS memory on B', () {
      final channels = [
        const VeroBridgeChannel(channelId: 3, name: 'Local Simplex'),
        const VeroBridgeChannel(channelId: 4, name: 'APRS'),
      ];
      final simplex = resolveVeroChannelLoad(
        requestedChannelId: 3,
        requestedVfo: 'B',
        channels: channels,
        currentDoubleChannel: 0,
      );
      expect(simplex.isValid, isTrue);
      expect(simplex.channelIndex, 0);
      expect(simplex.vfoIndex, 2);
      expect(simplex.dualChannel, 2);

      final aprsOnB = resolveVeroChannelLoad(
        requestedChannelId: 4,
        requestedVfo: 'B',
        channels: channels,
        currentDoubleChannel: 0,
      );
      expect(aprsOnB.isValid, isTrue);
      expect(aprsOnB.channelIndex, 1);
      expect(aprsOnB.vfoIndex, 2);
      expect(aprsOnB.disableAprsMode, isFalse);

      final aprsOnA = resolveVeroChannelLoad(
        requestedChannelId: 4,
        requestedVfo: 'A',
        channels: channels,
        currentDoubleChannel: 2,
      );
      expect(aprsOnA.isValid, isFalse);
      expect(aprsOnA.error, VeroChannelLoadError.aprsReservedForB);

      final missing = resolveVeroChannelLoad(
        requestedChannelId: 99,
        requestedVfo: 'A',
        channels: channels,
        currentDoubleChannel: 0,
      );
      expect(missing.isValid, isFalse);
      expect(missing.error, VeroChannelLoadError.channelUnavailable);
    });

  });

}
