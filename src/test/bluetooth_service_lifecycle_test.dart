import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/services/bluetooth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('late Classic connects are cleaned up after disconnect and disposal', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final firstConnectStarted = Completer<void>();
    final secondConnectStarted = Completer<void>();
    final allowFirstConnect = Completer<void>();
    final allowSecondConnect = Completer<void>();
    var connectCalls = 0;
    var disconnectCalls = 0;

    for (final channel in [
      'com.htcommander/bluetooth_classic_data',
      'com.htcommander/bluetooth_classic_audio',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.htcommander/bluetooth_classic'),
      (call) async {
        switch (call.method) {
          case 'connect':
            connectCalls++;
            if (connectCalls == 1) {
              firstConnectStarted.complete();
              await allowFirstConnect.future;
            } else if (connectCalls == 2) {
              secondConnectStarted.complete();
              await allowSecondConnect.future;
            }
            return true;
          case 'disconnect':
            disconnectCalls++;
            return true;
          default:
            return null;
        }
      },
    );

    final service = BluetoothService();
    addTearDown(() async {
      await service.dispose();
      for (final channel in [
        'com.htcommander/bluetooth_classic',
        'com.htcommander/bluetooth_classic_data',
        'com.htcommander/bluetooth_classic_audio',
      ]) {
        messenger.setMockMethodCallHandler(MethodChannel(channel), null);
      }
    });

    final firstConnection = service.connectToRadio(
      'AA:BB:CC:DD:EE:FF',
      'Test radio',
    );
    await firstConnectStarted.future.timeout(const Duration(seconds: 3));
    // A second tap for the same in-flight Classic connection must not start
    // another native handshake or return the reserved device ID as connected.
    expect(
      await service.connectToRadio('AA:BB:CC:DD:EE:FF', 'Test radio'),
      isNull,
    );
    expect(connectCalls, 1);

    // Explicit disconnect cancels a Classic handshake that has not yet been
    // published into the service's transport map.
    await service.disconnectRadio(100);
    allowFirstConnect.complete();
    expect(await firstConnection, isNull);
    expect(disconnectCalls, 1);

    // Service disposal must also clean a second local transport whose native
    // connect completes only after the service has already shut down.
    final secondConnection = service.connectToRadio(
      'AA:BB:CC:DD:EE:FF',
      'Test radio',
    );
    await secondConnectStarted.future.timeout(const Duration(seconds: 3));
    await service.dispose();
    allowSecondConnect.complete();

    expect(await secondConnection, isNull);
    expect(disconnectCalls, 2);
    expect(
      await service.connectToRadio('AA:BB:CC:DD:EE:FF', 'Test radio'),
      isNull,
    );
    // Teardown is idempotent even when an in-flight connect completes late.
    await service.dispose();
  });
}
