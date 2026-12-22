/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0
*/

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/gps/gps_data.dart';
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

  test('WriteChannel is rejected during a radio lock and restored after unlock', () async {
    await receive('FF010005000200090184EB0000');
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SetLock',
      data: SetLockData(usage: 'APRS', regionId: 0, channelId: 15),
    );
    expect(radio.lockUsage, 'APRS');

    transport.sent.clear();
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'WriteChannel',
      data: RadioChannelInfo(
        channelId: 15,
        name: 'Changed while locked',
        rxFreq: 145000000,
        txFreq: 145000000,
      ),
    );
    expect(transport.sent, isEmpty);

    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SetUnlock',
      data: SetUnlockData(usage: 'APRS'),
    );
    expect(radio.lockUsage, isNull);
    transport.sent.clear();

    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'WriteChannel',
      data: RadioChannelInfo(
        channelId: 15,
        name: 'Changed after unlock',
        rxFreq: 145000000,
        txFreq: 145000000,
      ),
    );
    expect(transport.sent, isNotEmpty);
  });

  test('FM and BSS configuration writes are rejected during a radio lock', () async {
    await receive('FF010005000200090184EB0000');
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SetLock',
      data: SetLockData(usage: 'APRS', regionId: 0, channelId: 15),
    );
    expect(radio.lockUsage, 'APRS');

    transport.sent.clear();
    broker.dispatch(deviceId: radio.deviceId, name: 'FmRadioSetMode', data: true);
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'FmRadioSetFrequency',
      data: 91500000,
    );
    broker.dispatch(deviceId: radio.deviceId, name: 'FmRadioSeekUp', data: null);
    broker.dispatch(deviceId: radio.deviceId, name: 'FmRadioSeekDown', data: null);
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SetBssSettings',
      data: RadioBssSettings.fromBytes(Uint8List(51)),
    );
    expect(transport.sent, isEmpty);

    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SetUnlock',
      data: SetUnlockData(usage: 'APRS'),
    );
    transport.sent.clear();
    broker.dispatch(deviceId: radio.deviceId, name: 'FmRadioSetMode', data: true);
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SetBssSettings',
      data: RadioBssSettings.fromBytes(Uint8List(51)),
    );
    expect(transport.sent, hasLength(2));
  });

  test('raw radio commands honor transmit permission and operation locks', () async {
    await receive('FF010005000200090184EB0000');

    broker.dispatch(deviceId: 0, name: 'AllowTransmit', data: 0);
    transport.sent.clear();
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SendRawCommand',
      data: Uint8List.fromList([0x00, 0x02, 0x00, 0x1F, 0x01]),
      store: false,
    );
    expect(transport.sent, isEmpty);
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SendRawCommand',
      data: Uint8List.fromList([0x00, 0x02, 0x00, 0x42, 0x00, 0x0D, 0x06]),
      store: false,
    );
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SendRawCommand',
      data: Uint8List.fromList([0x00, 0x02, 0x00, 0x20, 0x00, 0x00]),
      store: false,
    );
    expect(transport.sent, isEmpty);

    broker.dispatch(deviceId: 0, name: 'AllowTransmit', data: 1);
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SendRawCommand',
      data: Uint8List.fromList([0x00, 0x02, 0x00, 0x1F, 0x01]),
      store: false,
    );
    expect(transport.sent, hasLength(1));

    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SetLock',
      data: SetLockData(usage: 'APRS', regionId: 0, channelId: 15),
    );
    expect(radio.lockUsage, 'APRS');
    transport.sent.clear();

    // Read-only status queries remain available during a lock.
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SendRawCommand',
      data: Uint8List.fromList([0x00, 0x02, 0x00, 0x14]),
      store: false,
    );
    expect(transport.sent, hasLength(1));
    transport.sent.clear();

    // A raw channel/settings write must not bypass the lock.
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SendRawCommand',
      data: Uint8List.fromList([0x00, 0x02, 0x00, 0x0B, 0x01]),
      store: false,
    );
    expect(transport.sent, isEmpty);
  });

  test('GPS position updates obey transmit permission and operation locks', () async {
    broker.dispatch(deviceId: 0, name: 'AllowTransmit', data: 0);
    broker.dispatch(deviceId: 0, name: 'ShareSerialGpsLocation', data: 1);
    transport.sent.clear();

    final gps = GpsData(
      latitude: 41.8,
      longitude: -88.3,
      altitude: 220,
      speed: 0,
      heading: 0,
      fixQuality: 1,
      satellites: 8,
      isFixed: true,
      gpsTime: DateTime.now().toUtc(),
    );
    final position = RadioPosition.fromCoordinates(
      lat: gps.latitude,
      lon: gps.longitude,
      altitudeMetres: gps.altitude,
      speedKnots: gps.speed,
      headingDegrees: gps.heading,
      utcTime: gps.gpsTime,
    );

    broker.dispatch(
      deviceId: 1,
      name: 'GpsData',
      data: gps,
      store: false,
    );
    radio.setPosition(position);
    expect(transport.sent, isEmpty);

    broker.dispatch(deviceId: 0, name: 'AllowTransmit', data: 1);
    await receive('FF010005000200090184EB0000');
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'SetLock',
      data: SetLockData(usage: 'APRS', regionId: 0, channelId: 15),
    );
    expect(radio.lockUsage, 'APRS');
    transport.sent.clear();

    broker.dispatch(
      deviceId: 1,
      name: 'GpsData',
      data: gps,
      store: false,
    );
    radio.setPosition(position);
    expect(transport.sent, isEmpty);
  });

  test('transmission is denied when global permission is disabled', () async {
    broker.dispatch(deviceId: 0, name: 'AllowTransmit', data: 0);
    final accepted = radio.transmitTncData(
      Uint8List.fromList([0x01, 0x02, 0x03]),
      'APRS',
      channelId: 15,
      regionId: 0,
    );
    expect(accepted, 0);
    expect(transport.sent, isEmpty);
  });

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
  test('queued APRS-on-B waits for voice PTT release, then resumes', () async {
    await receive('FF010005000200090184EB0000');
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'TransmitVoicePCM',
      data: <String, Object?>{'hold': true},
      store: false,
    );

    final accepted = radio.transmitTncData(
      Uint8List.fromList([0x01, 0x02, 0x03]),
      'APRS',
      channelId: 15,
      regionId: 0,
    );
    expect(accepted, 3);
    expect(transport.sent, isEmpty);

    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'TransmitVoicePCM',
      data: <String, Object?>{'hold': false},
      store: false,
    );
    expect(transport.sent, hasLength(1));
  });

  test('queued APRS-on-B waits while B is receiving, then resumes when idle', () async {
    // B is the active receiving channel. The general clear-channel gate must
    // prevent a packet handoff even though A-priority arbitration is not active.
    await receive('FF0100050002000901B4FB8000');
    expect(radio.htStatus!.currChId, 15);
    expect(radio.htStatus!.isInRx, isTrue);

    final accepted = radio.transmitTncData(
      Uint8List.fromList([0x01, 0x02, 0x03]),
      'APRS',
      channelId: 15,
      regionId: 0,
    );
    expect(accepted, 3);
    expect(transport.sent, isEmpty);

    await receive('FF010005000200090184FB0000');
    expect(radio.htStatus!.isInRx, isFalse);
    expect(transport.sent, hasLength(1));
  });

  test('started APRS frame keeps PTT interlock through fragment ACK gaps', () async {
    final phases = <String>[];
    broker.subscribe(
      deviceId: radio.deviceId,
      name: 'AprsRadioTxState',
      callback: (_, __, data) {
        if (data is Map && data['phase'] is String) {
          phases.add(data['phase'] as String);
        }
      },
    );

    // Start with an idle radio and queue a frame large enough to fragment.
    await receive('FF010005000200090184EB0000');
    final accepted = radio.transmitTncData(
      Uint8List.fromList(List<int>.generate(120, (i) => i)),
      'APRS',
      channelId: 15,
      regionId: 0,
    );
    expect(accepted, 120);
    expect(transport.sent, hasLength(1));
    expect(phases.last, 'transmitting');

    // Voice claims the transmitter while fragment zero is already in flight.
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'TransmitVoicePCM',
      data: <String, Object?>{'hold': true},
      store: false,
    );
    // ACK fragment zero. The radio must report the whole APRS frame as
    // transmitting even though its continuation is momentarily queued.
    await receive('FF0100010002001F00');
    expect(phases.last, 'transmitting');
    expect(transport.sent, hasLength(1));

    // Once voice releases ownership, the remaining fragments may complete.
    broker.dispatch(
      deviceId: radio.deviceId,
      name: 'TransmitVoicePCM',
      data: <String, Object?>{'hold': false},
      store: false,
    );
    expect(transport.sent, hasLength(2));
    await receive('FF0100010002001F00');
    expect(transport.sent, hasLength(3));
    await receive('FF0100010002001F00');
    expect(phases.last, 'idle');
  });

  test(
    'disabling transmit cancels a queued TNC frame before channel becomes idle',
    () async {
      await receive('FF0100050002000901B4EB8000');
      final accepted = radio.transmitTncData(
        Uint8List.fromList([0x01, 0x02, 0x03]),
        'APRS',
        channelId: 15,
        regionId: 0,
      );
      expect(accepted, 3);
      expect(transport.sent, isEmpty);

      broker.dispatch(deviceId: 0, name: 'AllowTransmit', data: 0);

      // The channel becoming idle must not resurrect the cancelled queue entry.
      await receive('FF010005000200090184EB0000');
      expect(transport.sent, isEmpty);
      broker.dispatch(deviceId: 0, name: 'AllowTransmit', data: 1);
      expect(transport.sent, isEmpty);
    },
  );
  test(
    'disabling transmit during a fragmented frame prevents later fragments',
    () async {
      await receive('FF010005000200090184EB0000');
      final accepted = radio.transmitTncData(
        Uint8List.fromList(List<int>.generate(120, (i) => i)),
        'APRS',
        channelId: 15,
        regionId: 0,
      );
      expect(accepted, 120);
      expect(transport.sent, hasLength(1));

      broker.dispatch(deviceId: 0, name: 'AllowTransmit', data: 0);
      await receive('FF0100010002001F00');

      // Fragment zero was already handed to the radio, but no continuation may
      // be emitted after permission is revoked.
      expect(transport.sent, hasLength(1));
      broker.dispatch(deviceId: 0, name: 'AllowTransmit', data: 1);
      expect(transport.sent, hasLength(1));
    },
  );
}
