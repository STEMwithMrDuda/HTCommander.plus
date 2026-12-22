import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/services/bluetooth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('late Classic connection is cleaned up after service disposal', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final connectStarted = Completer<void>();
    final allowConnect = Completer<void>();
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
            if (!connectStarted.isCompleted) connectStarted.complete();
            await allowConnect.future;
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

    final connection = service.connectToRadio(
      'AA:BB:CC:DD:EE:FF',
      'Test radio',
    );
    await connectStarted.future.timeout(const Duration(seconds: 3));
    // A second tap for the same in-flight Classic connection must not start
    // another native handshake or return the reserved device ID as connected.
    expect(
      await service.connectToRadio('AA:BB:CC:DD:EE:FF', 'Test radio'),
      isNull,
    );
    expect(connectCalls, 1);

    await service.dispose();
    allowConnect.complete();

    expect(await connection, isNull);
    expect(disconnectCalls, 1);
    expect(
      await service.connectToRadio('AA:BB:CC:DD:EE:FF', 'Test radio'),
      isNull,
    );
    // Teardown is idempotent even when the in-flight connect completes late.
    await service.dispose();
  });
}
