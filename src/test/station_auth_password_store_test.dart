import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/models/station_info.dart';
import 'package:htcommander/services/station_auth_password_store.dart';

void main() {
  test('extracts, hydrates and sanitizes station authentication passwords', () {
    final legacy = [
      {
        'Callsign': 'n0call',
        'StationType': StationType.aprs.index,
        'TerminalProtocol': TerminalProtocol.x25Session.index,
        'AuthPassword': 'legacy-password',
        'Name': 'Test station',
      },
    ];

    final secrets = StationAuthPasswordStore.extractPasswords(legacy);
    expect(secrets, hasLength(1));
    expect(secrets.values, contains('legacy-password'));

    final sanitized = StationAuthPasswordStore.sanitize(legacy);
    expect((sanitized.single as Map).containsKey('AuthPassword'), isFalse);
    expect((sanitized.single as Map)['Name'], 'Test station');

    final hydrated = StationAuthPasswordStore.hydrate(sanitized, secrets);
    expect(hydrated.single['AuthPassword'], 'legacy-password');
    expect(
      StationAuthPasswordStore.decode(jsonEncode(secrets)),
      secrets,
    );
  });

  test('normalizes callsign and station identity consistently', () {
    final upper = StationInfo(
      callsign: 'N0CALL',
      stationType: StationType.aprs,
      terminalProtocol: TerminalProtocol.x25Session,
    );
    final lower = StationInfo(
      callsign: 'n0call',
      stationType: StationType.aprs,
      terminalProtocol: TerminalProtocol.x25Session,
    );
    final zeroSsid = StationInfo(
      callsign: 'N0CALL-0',
      stationType: StationType.aprs,
      terminalProtocol: TerminalProtocol.x25Session,
    );
    expect(
      StationAuthPasswordStore.keyFor(upper),
      StationAuthPasswordStore.keyFor(lower),
    );
    expect(
      StationAuthPasswordStore.keyFor(upper),
      StationAuthPasswordStore.keyFor(zeroSsid),
    );
  });
}
