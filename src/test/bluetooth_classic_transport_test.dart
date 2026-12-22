import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/bluetooth_classic_transport.dart';
import 'package:htcommander/radio/radio_transport.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reconnect waits for unexpected disconnect cleanup', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var connectCalls = 0;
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
            return true;
          case 'disconnect':
            return true;
          default:
            return null;
        }
      },
    );

    final transport = BluetoothClassicTransport();
    final device = DiscoveredDevice(
      id: 'AA:BB:CC:DD:EE:FF',
      name: 'Test radio',
      type: BluetoothType.classic,
    );
    addTearDown(() async {
      await transport.dispose();
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.htcommander/bluetooth_classic'),
        null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.htcommander/bluetooth_classic_data'),
        null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.htcommander/bluetooth_classic_audio'),
        null,
      );
    });

    expect(await transport.connect(device), isTrue);
    expect(transport.state, TransportState.connected);

    ServicesBinding.instance.channelBuffers.push(
      'com.htcommander/bluetooth_classic_data',
      const StandardMethodCodec().encodeSuccessEnvelope({
        'event': 'disconnected',
        'address': device.id,
      }),
      (_) {},
    );
    await pumpEventQueue();

    expect(transport.state, TransportState.disconnected);
    expect(await transport.connect(device), isTrue);
    expect(connectCalls, 2);
    expect(transport.state, TransportState.connected);

    await transport.dispose();
    expect(await transport.connect(device), isFalse);
  });
}
