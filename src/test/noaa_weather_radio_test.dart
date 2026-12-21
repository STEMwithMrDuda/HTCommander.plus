/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0
*/

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/radio_models.dart';

void main() {
  group('RadioSettings NOAA fields', () {
    RadioSettings settingsWithByte15(int value) {
      final raw = Uint8List(25);
      raw[15] = value;
      return RadioSettings.fromBytes(raw);
    }

    test('parses the four-bit NOAA channel field', () {
      expect(settingsWithByte15(0x00).noaaCh, 0);
      expect(settingsWithByte15(0x1C).noaaCh, 7);
      expect(settingsWithByte15(0x3C).noaaCh, 15);
    });

    test('writes NOAA channel and monitor mode without clobbering TX power', () {
      final settings = settingsWithByte15(0x03);
      final data = settings.toByteArrayWith(noaaCh: 6, wxMode: 1);

      // Header-stripped payload index 10 is original settings byte 15:
      // weather mode = 01 in bits 7-6, NOAA channel = 0110 in bits 5-2,
      // and the original VFO1 TX-power bits 1-0 remain unchanged.
      expect(data[10], 0x5B);

      final restoredRaw = Uint8List(25);
      restoredRaw.setRange(5, 25, data);
      final roundTrip = RadioSettings.fromBytes(restoredRaw);
      expect(roundTrip.noaaCh, 6);
      expect(roundTrip.wxMode, 1);
      expect(roundTrip.vfolTxPowerX, 3);
    });

    test('uses reserved channel ID 254 without writing a memory record', () {
      final settings = settingsWithByte15(0);
      final data = settings.toByteArrayWith(
        channelA: 254,
        doubleChannel: 1,
        noaaCh: 2,
        wxMode: 1,
      );
      final restoredRaw = Uint8List(25);
      restoredRaw.setRange(5, 25, data);
      final roundTrip = RadioSettings.fromBytes(restoredRaw);
      expect(roundTrip.channelA, 254);
      expect(roundTrip.doubleChannel, 1);
      expect(roundTrip.noaaCh, 2);
      expect(roundTrip.wxMode, 1);
    });

    test('preserves NOAA channel when changing only weather mode', () {
      final settings = settingsWithByte15(0x1D);
      final data = settings.toByteArrayWith(wxMode: 2);
      expect(data[10] & 0x3C, 0x1C);
      expect(data[10] >> 6, 2);
      expect(data[10] & 0x03, 1);
    });

    test('rejects NOAA channel values outside the four-bit field', () {
      final settings = settingsWithByte15(0);
      expect(() => settings.toByteArrayWith(noaaCh: -1), throwsRangeError);
      expect(() => settings.toByteArrayWith(noaaCh: 16), throwsRangeError);
    });
  });
}
