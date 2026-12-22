import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/services/host_bridge.dart';

void main() {
  test('web server access password is never synchronized to browsers', () {
    expect(HostBridge.isSecretSetting('webServerPassword'), isTrue);
    expect(HostBridge.isSyncedSetting('webServerPassword'), isFalse);
  });

  test('APRS-IS passcode is classified as a host-only credential', () {
    expect(HostBridge.isSecretSetting('AprsIsPasscode'), isTrue);
    expect(HostBridge.isSyncedSetting('AprsIsPasscode'), isFalse);
    expect(
      HostBridge.configuredCredentials({'AprsIsPasscode': '123456'}),
      ['AprsIsPasscode'],
    );
  });

  test('saved AllStar node records with embedded IAX secrets never sync', () {
    expect(HostBridge.isSecretSetting('AllStarNodes'), isTrue);
    expect(HostBridge.isSyncedSetting('AllStarNodes'), isFalse);
    expect(
      HostBridge.configuredCredentials({
        'AllStarNodes': [
          {'NodeNumber': '12345', 'Secret': 'never-share-this'},
        ],
      }),
      ['AllStarNodes'],
    );
  });

  test('remote browsers cannot change the web server bind address', () {
    expect(HostBridge.hostOnlySettings, contains('webServerLocalOnly'));
    expect(HostBridge.isSyncedSetting('webServerLocalOnly'), isTrue);
  });
}
