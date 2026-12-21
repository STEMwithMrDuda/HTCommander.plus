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
}
