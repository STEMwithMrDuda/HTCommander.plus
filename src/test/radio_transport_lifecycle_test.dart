import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/radio.dart';
import 'package:htcommander/radio/radio_models.dart';
import 'package:htcommander/radio/radio_transport.dart';

class _LifecycleTransport implements RadioTransport {
  final states = StreamController<TransportState>.broadcast();
  final data = StreamController<Uint8List>.broadcast();
  TransportState currentState = TransportState.connected;

  @override
  TransportState get state => currentState;
  @override
  Stream<TransportState> get stateStream => states.stream;
  @override
  Stream<Uint8List> get dataStream => data.stream;
  @override
  DiscoveredDevice? get connectedDevice => DiscoveredDevice(
    id: 'test-radio',
    name: 'Test Radio',
    type: BluetoothType.ble,
  );
  @override
  Stream<DiscoveredDevice> get scanStream => const Stream.empty();
  @override
  Future<void> startScan({Duration timeout = const Duration(seconds: 10)}) async {}
  @override
  Future<void> stopScan() async {}
  @override
  Future<bool> connect(DiscoveredDevice device) async => true;
  @override
  Future<void> disconnect() async {
    currentState = TransportState.disconnected;
    if (!states.isClosed) states.add(currentState);
  }
  @override
  Future<bool> send(Uint8List bytes) async => true;
  @override
  Future<int> requestMtu(int mtu) async => 512;
  @override
  Future<void> dispose() async {
    await states.close();
    await data.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('transport stream failure disconnects radio and dispose detaches listeners', () async {
    final transport = _LifecycleTransport();
    final radio = Radio(deviceId: 991, macAddress: 'test-radio');

    await radio.connect(transport);
    expect(radio.state, RadioState.connected);
    expect(transport.states.hasListener, isTrue);
    expect(transport.data.hasListener, isTrue);

    transport.data.addError(StateError('simulated transport failure'));
    await Future<void>.delayed(Duration.zero);
    expect(radio.state, RadioState.disconnected);

    radio.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(transport.states.hasListener, isFalse);
    expect(transport.data.hasListener, isFalse);
    await transport.dispose();
  });

  test('transport state stream failure disconnects radio', () async {
    final transport = _LifecycleTransport();
    final radio = Radio(deviceId: 992, macAddress: 'test-radio-state');

    await radio.connect(transport);
    expect(radio.state, RadioState.connected);

    transport.states.addError(StateError('simulated state stream failure'));
    await Future<void>.delayed(Duration.zero);
    expect(radio.state, RadioState.disconnected);

    radio.dispose();
    await transport.dispose();
  });

}
