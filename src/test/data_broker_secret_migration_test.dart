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
  Completer<void>? tombstoneWritten;

  setUp(() async {
    DataBroker.reset();
    secureValues.clear();
    tombstoneWritten = Completer<void>();
    SharedPreferences.setMockInitialValues({
      'databroker_AllStarPassword': 'old-plaintext-password',
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, (call) async {
          final arguments = Map<Object?, Object?>.from(
            call.arguments as Map,
          );
          final key = arguments['key'] as String;
          switch (call.method) {
            case 'read':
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
  });

  tearDown(() async {
    DataBroker.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, null);
    SharedPreferences.setMockInitialValues({});
  });

  test('deleting a credential writes a secure tombstone', () async {
    await DataBroker.initialize();

    DataBroker.dispatch(
      deviceId: 0,
      name: 'AllStarPassword',
      data: null,
      store: true,
    );
    await tombstoneWritten!.future.timeout(const Duration(seconds: 3));

    expect(
      secureValues['htc_secret_AllStarPassword'],
      _deletedTombstone,
    );
  });

  test('a secure deletion tombstone prevents legacy credential resurrection',
      () async {
    secureValues['htc_secret_AllStarPassword'] = _deletedTombstone;
    await DataBroker.initialize();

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
