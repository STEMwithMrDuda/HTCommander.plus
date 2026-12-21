import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/aprs/aprs_link_policy.dart';

void main() {
  group('parseAprsLinkPolicy', () {
    test('accepts the four supported delivery choices', () {
      expect(parseAprsLinkPolicy('automatic'), AprsLinkPolicy.automatic);
      expect(parseAprsLinkPolicy('rf'), AprsLinkPolicy.rfOnly);
      expect(parseAprsLinkPolicy('internet'), AprsLinkPolicy.internetOnly);
      expect(parseAprsLinkPolicy('both'), AprsLinkPolicy.both);
    });

    test('accepts case and whitespace variations', () {
      expect(parseAprsLinkPolicy(' RF '), AprsLinkPolicy.rfOnly);
      expect(parseAprsLinkPolicy('InternetOnly'), AprsLinkPolicy.internetOnly);
    });

    test('rejects unknown or malformed values', () {
      for (final value in <Object?>[null, 1, true, '', 'manual', 'rf-and-internet']) {
        expect(parseAprsLinkPolicy(value), isNull, reason: 'value: $value');
      }
    });
  });
}
