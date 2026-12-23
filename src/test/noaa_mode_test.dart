/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/noaa_mode.dart';

void main() {
  group('NOAA receive-mode detection', () {
    test('recognizes reserved VFO A channel 254 and above', () {
      expect(isNoaaReceiveMode(settings: {'channelA': 254}), isTrue);
      expect(isNoaaReceiveMode(settings: {'ChannelA': 260}), isTrue);
    });

    test('does not treat ordinary memory channels as NOAA mode', () {
      expect(isNoaaReceiveMode(settings: {'channelA': 253}), isFalse);
      expect(isNoaaReceiveMode(settings: {'channelA': 99}), isFalse);
    });

    test('recognizes NOAA from current HT status when settings are absent', () {
      expect(isNoaaReceiveMode(htStatus: {'currChId': 254}), isTrue);
      expect(isNoaaReceiveMode(htStatus: {'CurrChId': 260}), isTrue);
    });

    test('returns false when neither settings nor status indicate NOAA', () {
      expect(isNoaaReceiveMode(), isFalse);
      expect(
        isNoaaReceiveMode(
          settings: {'channelA': 12},
          htStatus: {'currChId': 12},
        ),
        isFalse,
      );
    });
  });
}
