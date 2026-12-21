import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/aprs_frequency.dart';

void main() {
  const ranges = <Map<String, int>>[
    {'lowHz': 136000000, 'highHz': 174000000, 'mod': 2},
    {'lowHz': 300000000, 'highHz': 550000000, 'mod': 2},
    {'lowHz': 108000000, 'highHz': 136000000, 'mod': 0},
  ];

  test('accepts frequencies inside FM transmit/receive capability ranges', () {
    expect(isAprsFrequencyWithinRadioCapability(144390000, ranges), isTrue);
    expect(isAprsFrequencyWithinRadioCapability(433500000, ranges), isTrue);
  });

  test('rejects frequencies outside the radio-reported capability', () {
    expect(isAprsFrequencyWithinRadioCapability(174000001, ranges), isFalse);
    expect(isAprsFrequencyWithinRadioCapability(900000000, ranges), isFalse);
  });

  test('does not treat receive-only ranges as APRS transmit capability', () {
    expect(isAprsFrequencyWithinRadioCapability(120000000, ranges), isFalse);
  });

  test('does not impose an amateur-band legality list', () {
    // This unusual frequency is accepted because the radio reports it as
    // FM-capable; the application leaves operating legality to the operator.
    expect(isAprsFrequencyWithinRadioCapability(500000000, ranges), isTrue);
  });

  test('fails closed when radio capability data is unavailable', () {
    expect(isAprsFrequencyWithinRadioCapability(144390000, null), isFalse);
    expect(isAprsFrequencyWithinRadioCapability(144390000, const []), isFalse);
  });

  test('rejects malformed or fractional radio capability ranges', () {
    final malformed = <Object?>[
      {'lowHz': 136000000.5, 'highHz': 174000000, 'mod': 2},
      {'lowHz': 136000000, 'highHz': double.infinity, 'mod': 2},
      {'lowHz': 174000000, 'highHz': 136000000, 'mod': 2},
      {'lowHz': 0, 'highHz': 174000000, 'mod': 2},
      {'lowHz': 136000000, 'highHz': 174000000, 'mod': 2.5},
      'not a range',
      null,
    ];
    expect(
      isAprsFrequencyWithinRadioCapability(144390000, malformed),
      isFalse,
    );
  });

}
