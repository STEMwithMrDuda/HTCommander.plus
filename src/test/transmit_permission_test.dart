import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/transmit_permission.dart';

void main() {
  group('transmitPermissionEnabled', () {
    test('only explicit supported true values grant permission', () {
      expect(transmitPermissionEnabled(1), isTrue);
      expect(transmitPermissionEnabled('1'), isTrue);
      expect(transmitPermissionEnabled(true), isTrue);
      expect(transmitPermissionEnabled(0), isFalse);
      expect(transmitPermissionEnabled('0'), isFalse);
      expect(transmitPermissionEnabled(false), isFalse);
      expect(transmitPermissionEnabled(null), isFalse);
      expect(transmitPermissionEnabled('true'), isFalse);
      expect(transmitPermissionEnabled(2), isFalse);
    });
  });

  group('mayAcceptVoiceTransmit', () {
    test('blocks PCM and key-up while permission is disabled', () {
      final pcm = <String, Object?>{'data': <int>[1, 2, 3]};
      expect(mayAcceptVoiceTransmit(allowed: false, payload: pcm), isFalse);
      expect(mayAcceptVoiceTransmit(allowed: false, payload: [1, 2, 3]), isFalse);
      expect(
        mayAcceptVoiceTransmit(
          allowed: false,
          payload: <String, Object?>{'hold': true},
        ),
        isFalse,
      );
    });

    test('allows explicit hold release while permission is disabled', () {
      expect(
        mayAcceptVoiceTransmit(
          allowed: false,
          payload: <String, Object?>{'hold': false},
        ),
        isTrue,
      );
      expect(
        mayAcceptVoiceTransmit(
          allowed: false,
          payload: <String, Object?>{'Hold': false},
        ),
        isTrue,
      );
    });

    test('allows valid transmit payloads when permission is enabled', () {
      expect(
        mayAcceptVoiceTransmit(
          allowed: true,
          payload: <String, Object?>{'data': <int>[1, 2, 3]},
        ),
        isTrue,
      );
    });
  });
}
