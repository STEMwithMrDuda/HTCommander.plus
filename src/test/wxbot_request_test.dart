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
  group('WXBOT lifecycle decisions', () {
    test('manual and automatic requests share one pending deadline', () {
      final now = DateTime.utc(2026, 12, 21, 12);
      final until = wxBotPendingUntil(now);
      expect(
        DateTime.fromMillisecondsSinceEpoch(until, isUtc: true),
        now.add(const Duration(minutes: 5)),
      );
      expect(isWxBotRequestPending(until, now), isTrue);
      expect(
        isWxBotRequestPending(until, now.add(const Duration(minutes: 4, seconds: 59))),
        isTrue,
      );
      expect(
        isWxBotRequestPending(until, now.add(const Duration(minutes: 5))),
        isFalse,
      );
      expect(isWxBotRequestPending(null, now), isFalse);
    });

    test('automatic request is skipped for disabled, pending, invalid or unavailable RF', () {
      bool allowed({
        bool enabled = true,
        bool pending = false,
        String location = '60504',
        int radioDeviceId = 7,
        bool allowTransmit = true,
        bool radioLocked = false,
      }) => canSendAutomaticWxBotRequest(
        enabled: enabled,
        pending: pending,
        location: location,
        radioDeviceId: radioDeviceId,
        allowTransmit: allowTransmit,
        radioLocked: radioLocked,
      );

      expect(allowed(), isTrue);
      expect(allowed(enabled: false), isFalse);
      expect(allowed(pending: true), isFalse);
      expect(allowed(location: '  '), isFalse);
      expect(allowed(radioDeviceId: -1), isFalse);
      expect(allowed(allowTransmit: false), isFalse);
      expect(allowed(radioLocked: true), isFalse);
    });

    test('Plus automatic WXBOT uses only the selected radio', () {
      expect(
        selectedPlusWxBotRadioDeviceId(
          selectedRadioDeviceId: 7,
          selectedRadioConnected: true,
          selectedRadioHasAprsChannel: true,
        ),
        7,
      );
      expect(
        selectedPlusWxBotRadioDeviceId(
          selectedRadioDeviceId: 0,
          selectedRadioConnected: true,
          selectedRadioHasAprsChannel: true,
        ),
        isNull,
      );
      expect(
        selectedPlusWxBotRadioDeviceId(
          selectedRadioDeviceId: 7,
          selectedRadioConnected: false,
          selectedRadioHasAprsChannel: true,
        ),
        isNull,
      );
      expect(
        selectedPlusWxBotRadioDeviceId(
          selectedRadioDeviceId: 7,
          selectedRadioConnected: true,
          selectedRadioHasAprsChannel: false,
        ),
        isNull,
      );
    });

    test('only a matching incoming RF WXBOT reply releases the pending request', () {
      bool matches({
        bool incoming = true,
        bool fromAprsIs = false,
        String source = 'WXBOT',
        String addressee = 'N0CALL-7',
        String localCallsign = 'N0CALL-7',
      }) => isMatchingWxBotRfReply(
        incoming: incoming,
        fromAprsIs: fromAprsIs,
        source: source,
        addressee: addressee,
        localCallsign: localCallsign,
      );

      expect(matches(), isTrue);
      expect(matches(source: 'WXBOT-0'), isTrue);
      expect(matches(source: 'WXBOT-1'), isTrue);
      expect(matches(source: 'wxbot-15'), isTrue);
      expect(matches(source: 'WXBOT-01'), isFalse);
      expect(matches(addressee: 'N0CALL', localCallsign: 'N0CALL-0'), isTrue);
      expect(matches(source: 'WXBOTX'), isFalse);
      expect(matches(source: 'WXBOT-16'), isFalse);
      expect(matches(source: 'WXBOT-1-2'), isFalse);
      expect(matches(fromAprsIs: true), isFalse);
      expect(matches(incoming: false), isFalse);
      expect(matches(source: 'OTHER'), isFalse);
      expect(matches(addressee: 'SOMEONE'), isFalse);
      expect(matches(localCallsign: ''), isFalse);
    });
  });

}
