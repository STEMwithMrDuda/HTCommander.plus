import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/aprs/aprs_events.dart';
import 'package:htcommander/aprs/aprs_link_policy.dart';

void main() {
  test('AprsSendMessageData preserves an optional request correlation ID', () {
    const request = AprsSendMessageData(
      destination: 'WXBOT',
      message: '60504 today brief',
      radioDeviceId: 7,
      policy: AprsLinkPolicy.rfOnly,
      requestId: 'request-123',
    );

    final decoded = AprsSendMessageData.fromJson(request.toJson());

    expect(decoded.requestId, 'request-123');
    expect(decoded.toJson()['requestId'], 'request-123');
    expect(decoded.destination, 'WXBOT');
    expect(decoded.policy, AprsLinkPolicy.rfOnly);
  });

  test('legacy APRS send payloads remain valid without a request ID', () {
    final decoded = AprsSendMessageData.fromJson({
      'destination': 'N0CALL',
      'message': 'hello',
      'radioDeviceId': 7,
    });

    expect(decoded.requestId, isNull);
    expect(decoded.toJson()['requestId'], isNull);
    expect(decoded.policy, AprsLinkPolicy.automatic);
  });
}
