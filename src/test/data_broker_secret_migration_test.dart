import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:htcommander/services/data_broker.dart';

const _secureStorageChannel =
    MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
const _deletedTombstone = '__HTCOMMANDER_SECRET_DELETED_7D3F6A1B__';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final secureValues = <String, String>{};
  final failedReads = <String>{};
  Completer<void>? tombstoneWritten;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, (call) async {
          final arguments = Map<Object?, Object?>.from(
            call.arguments as Map,
          );
          final key = arguments['key'] as String;
          switch (call.method) {
            case 'read':
              if (failedReads.contains(key)) {
                throw PlatformException(
                  code: 'secure-storage-unavailable',
                );
              }
              return secureValues[key];
            case 'write':
              secureValues[key] = arguments['value'] as String;
              if (key == 'htc_secret_AllStarPassword' &&
                  arguments['value'] == _deletedTombstone &&
                  tombstoneWritten != null &&
                  !tombstoneWritten!.isCompleted) {
                tombstoneWritten!.complete();
              }
              return null;
            case 'delete':
              secureValues.remove(key);
              return null;
            case 'containsKey':
              return secureValues.containsKey(key);
            default:
              return null;
          }
        });
    await DataBroker.initialize();
  });

  setUp(() async {
    DataBroker.reset();
    secureValues.clear();
    failedReads.clear();
    tombstoneWritten = Completer<void>();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString(
      'databroker_AllStarPassword',
      'old-plaintext-password',
    );
  });

  tearDownAll(() async {
    DataBroker.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, null);
  });

  test('deleting a credential writes a secure tombstone', () async {
    DataBroker.dispatch(
      deviceId: 0,
      name: 'AllStarPassword',
      data: null,
      store: true,
    );
    await tombstoneWritten!.future.timeout(const Duration(seconds: 3));

    final prefs = await SharedPreferences.getInstance();
    for (var attempt = 0;
        attempt < 20 && prefs.containsKey('databroker_AllStarPassword');
        attempt++) {
      await Future<void>.delayed(Duration.zero);
    }

    expect(
      secureValues['htc_secret_AllStarPassword'],
      _deletedTombstone,
    );
    expect(prefs.containsKey('databroker_AllStarPassword'), isFalse);
  });

  test('migrates APRS-IS passcode to secure storage', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('databroker_AprsIsPasscode', 'legacy-aprs-passcode');

    await DataBroker.loadSecrets();

    expect(
      secureValues['htc_secret_AprsIsPasscode'],
      'legacy-aprs-passcode',
    );
    expect(prefs.containsKey('databroker_AprsIsPasscode'), isFalse);
    expect(
      DataBroker.getValue<String>(0, 'AprsIsPasscode', ''),
      'legacy-aprs-passcode',
    );
  });

  test('migrates legacy plaintext only after a successful secure read',
      () async {
    await DataBroker.loadSecrets();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('databroker_AllStarPassword'), isFalse);
    expect(
      secureValues['htc_secret_AllStarPassword'],
      'old-plaintext-password',
    );
    expect(
      DataBroker.getValue<String>(0, 'AllStarPassword', 'missing'),
      'old-plaintext-password',
    );
  });

  test('secure read failure never falls back to plaintext preferences',
      () async {
    failedReads.add('htc_secret_AllStarPassword');

    await DataBroker.loadSecrets();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('databroker_AllStarPassword'),
        'old-plaintext-password');
    expect(
      DataBroker.getValue<String>(0, 'AllStarPassword', 'missing'),
      'missing',
    );
  });

  test('a secure deletion tombstone prevents legacy credential resurrection',
      () async {
    secureValues['htc_secret_AllStarPassword'] = _deletedTombstone;

    await DataBroker.loadSecrets();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('databroker_AllStarPassword'), isFalse);
    expect(
      DataBroker.getValue<String>(0, 'AllStarPassword', 'missing'),
      'missing',
    );
    // Keep the tombstone: it remains authoritative if a backup scrub or
    // preference cleanup had failed during the original deletion.
    expect(
      secureValues['htc_secret_AllStarPassword'],
      _deletedTombstone,
    );
  });
}
