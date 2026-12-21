/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0
*/

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/radio.dart';
import 'package:htcommander/radio/radio_models.dart';
import 'package:htcommander/radio/radio_transport.dart';
import 'package:htcommander/radio/utils.dart';
import 'package:htcommander/services/data_broker_client.dart';

class _RecordingTransport extends MockRadioTransport {
  final sent = <String>[];

  @override
  TransportState get state => TransportState.connected;

  @override
  Future<void> disconnect() async {}

  @override
  Future<bool> send(Uint8List data) async {
    sent.add(RadioUtils.bytesToHex(data));
    return true;
  }
}

void main() {
  late Radio radio;
  late _RecordingTransport transport;
  late DataBrokerClient broker;

  setUp(() async {
    broker = DataBrokerClient();
    // Radio transmission is opt-in in the shared broker; enable it explicitly
    // so this test exercises queue arbitration rather than the TX permission.
    broker.dispatch(deviceId: 0, name: 'AllowTransmit', data: 1);
    transport = _RecordingTransport();
    radio = Radio(deviceId: 9160, macAddress: 'test');
    await radio.connect(transport);

    radio.channels = List.generate(
      16,
      (id) => RadioChannelInfo(
        channelId: id,
        name: id == 15 ? 'APRS' : 'Channel $id',
        rxFreq: id == 15 ? 144390000 : 146520000,
        txFreq: id == 15 ? 144390000 : 146520000,
      ),
    );

    // Channel A = 14, Channel B = 15, dual-channel mode selects A.
    final settingsBytes = Uint8List(26);
    settingsBytes[5] = 0xEF;
    settingsBytes[6] = 0x10;
    radio.settings = RadioSettings.fromBytes(settingsBytes);
    transport.sent.clear();
  });

  tearDown(() async {
    radio.dispose();
    broker.dispose();
    await transport.dispose();
  });

  Future<void> receive(String hex) async {
    transport.simulateReceive(RadioUtils.hexStringToByteArray(hex)!);
    await Future<void>.delayed(Duration.zero);
  }

  test('queued APRS-on-B resumes when voice A reception ends', () async {
    // Live status identifies channel A (14) receiving with non-zero RSSI.
    await receive('FF0100050002000901B4EB8000');
    expect(radio.htStatus!.currChId, 14);
    expect(radio.htStatus!.isInRx, isTrue);

    final accepted = radio.transmitTncData(
      Uint8List.fromList([0x01, 0x02, 0x03]),
      'APRS',
      channelId: 15,
      regionId: 0,
    );
    expect(accepted, 3);
    // The packet is safely queued while A is receiving.
    expect(transport.sent, isEmpty);

    // The radio reports A idle. No settings change or PTT release is expected.
    await receive('FF010005000200090184EB0000');
    expect(radio.htStatus!.currChId, 14);
    expect(radio.htStatus!.isInRx, isFalse);
    expect(radio.htStatus!.rssi, 0);

    // The status transition itself must wake the queue and hand off the frame.
    expect(transport.sent, isNotEmpty);
  });
}
