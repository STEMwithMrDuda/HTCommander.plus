import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/services/host_bridge.dart';

void main() {
  test('web server access password is never synchronized to browsers', () {
    expect(HostBridge.isSecretSetting('webServerPassword'), isTrue);
    expect(HostBridge.isSyncedSetting('webServerPassword'), isFalse);
  });

  test('saved AllStar node records with embedded IAX secrets never sync', () {
    expect(HostBridge.isSecretSetting('AllStarNodes'), isTrue);
    expect(HostBridge.isSyncedSetting('AllStarNodes'), isFalse);
    expect(HostBridge.isSyncedSetting('Stations'), isTrue);
    expect(HostBridge.hostOnlySettings.contains('Stations'), isTrue);
    expect(
      HostBridge.configuredCredentials({
        'AllStarNodes': [
          {'NodeNumber': '12345', 'Secret': 'never-share-this'},
        ],
      }),
      ['AllStarNodes'],
    );
  });

  test('station metadata sync strips APRS auth passwords and stays host-owned', () {
    final stations = [
      {
        'Callsign': 'K1ABC',
        'Name': 'Primary station',
        'AuthPassword': 'private-one',
        'Latitude': 41.0,
      },
      {
        'Callsign': 'K2XYZ',
        'authPassword': 'private-two',
        'password': 'legacy-private',
      },
    ];

    final synchronized =
        HostBridge.sanitizeSyncedValue('Stations', stations) as List;

    expect(synchronized, [
      {
        'Callsign': 'K1ABC',
        'Name': 'Primary station',
        'Latitude': 41.0,
      },
      {'Callsign': 'K2XYZ'},
    ]);
    expect(stations.first['AuthPassword'], 'private-one');
    expect(HostBridge.isSyncedSetting('Stations'), isTrue);
    expect(HostBridge.hostOnlySettings.contains('Stations'), isTrue);
  });

  test('remote browsers cannot change the web server bind address', () {
    expect(HostBridge.hostOnlySettings, contains('webServerLocalOnly'));
    expect(HostBridge.isSyncedSetting('webServerLocalOnly'), isTrue);
  });
}
