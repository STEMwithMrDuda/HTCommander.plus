import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/aprs/wxbot_request.dart';

void main() {
  group('normalizeWxBotAutoInterval', () {
    test('accepts only the four supported whole-minute intervals', () {
      expect(normalizeWxBotAutoInterval(30), 30);
      expect(normalizeWxBotAutoInterval(60), 60);
      expect(normalizeWxBotAutoInterval(120), 120);
      expect(normalizeWxBotAutoInterval(240), 240);
    });

    test('uses the fallback for unsupported, fractional and non-finite input', () {
      expect(normalizeWxBotAutoInterval(15), 60);
      expect(normalizeWxBotAutoInterval(90), 60);
      expect(normalizeWxBotAutoInterval(30.5), 60);
      expect(normalizeWxBotAutoInterval(double.nan), 60);
      expect(normalizeWxBotAutoInterval('60'), 60);
      expect(normalizeWxBotAutoInterval(90, fallback: 30), 30);
    });
  });

  group('wxBotRouteFromSettings', () {
    test('uses the selected saved route and preserves path order', () {
      expect(
        wxBotRouteFromSettings(
          'Local|WIDE1-1,WIDE2-1|Alternate|WIDE2-2',
          1,
        ),
        ['Alternate', 'WIDE2-2'],
      );
      expect(
        wxBotRouteFromSettings('Local|WIDE1-1,WIDE2-1', 0),
        ['Local', 'WIDE1-1', 'WIDE2-1'],
      );
    });

    test('falls back to first route for an invalid index and null for none', () {
      expect(
        wxBotRouteFromSettings('Local|WIDE1-1|Alternate|WIDE2-2', 8),
        ['Local', 'WIDE1-1'],
      );
      expect(wxBotRouteFromSettings('', 0), isNull);
      expect(wxBotRouteFromSettings('|', 0), isNull);
    });
  });

  group('buildWxBotRequestMessage', () {
    test('formats the gateway command using the selected saved options', () {
      expect(
        buildWxBotRequestMessage(
          location: '  60504  ',
          timeIndex: 0,
          reportIndex: 0,
        ),
        '60504 today brief',
      );
      expect(
        buildWxBotRequestMessage(
          location: 'KANE COUNTY',
          timeIndex: 3,
          reportIndex: 1,
        ),
        'KANE COUNTY tomorrow night full',
      );
      expect(
        buildWxBotRequestMessage(
          location: 'Chicago',
          timeIndex: 17,
          reportIndex: 4,
        ),
        'Chicago sunday night cwop',
      );
    });

    test('rejects empty location and out-of-range option indexes', () {
      expect(
        buildWxBotRequestMessage(location: ' ', timeIndex: 0, reportIndex: 0),
        isNull,
      );
      expect(
        buildWxBotRequestMessage(location: '60504', timeIndex: -1, reportIndex: 0),
        isNull,
      );
      expect(
        buildWxBotRequestMessage(location: '60504', timeIndex: 18, reportIndex: 0),
        isNull,
      );
      expect(
        buildWxBotRequestMessage(location: '60504', timeIndex: 0, reportIndex: 5),
        isNull,
      );
    });
  });
}
