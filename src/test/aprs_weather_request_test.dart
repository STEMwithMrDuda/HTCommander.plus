import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/dialogs/aprs_weather_dialog.dart';

void main() {
  group('buildAprsWeatherRequestMessage', () {
    test('uses the existing WXBOT location, time, and report format', () {
      expect(
        buildAprsWeatherRequestMessage(
          location: '94089',
          timeIndex: 0,
          reportIndex: 0,
        ),
        '94089 today brief',
      );
      expect(
        buildAprsWeatherRequestMessage(
          location: 'EN52',
          timeIndex: 2,
          reportIndex: 1,
        ),
        'EN52 tomorrow full',
      );
    });

    test('rejects missing locations and invalid saved selections', () {
      expect(
        buildAprsWeatherRequestMessage(
          location: '',
          timeIndex: 0,
          reportIndex: 0,
        ),
        isNull,
      );
      expect(
        buildAprsWeatherRequestMessage(
          location: '94089',
          timeIndex: 99,
          reportIndex: 0,
        ),
        isNull,
      );
      expect(
        buildAprsWeatherRequestMessage(
          location: '94089',
          timeIndex: 0,
          reportIndex: -1,
        ),
        isNull,
      );
    });
  });
}
