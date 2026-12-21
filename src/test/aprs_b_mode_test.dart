/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0
*/

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/aprs_b_mode.dart';
import 'package:htcommander/radio/radio_models.dart';

void main() {
  group('APRS-on-B memory selection', () {
    final channels = [
      RadioChannelInfo(channelId: 0, name: 'Voice'),
      RadioChannelInfo(channelId: 1, name: 'aprs'),
      RadioChannelInfo(channelId: 2, name: 'APRS'),
    ];

    test('finds the APRS memory by name, ignoring case and whitespace', () {
      expect(findAprsMemoryIndex(channels), 1);
    });

    test('never selects the channel currently assigned to A', () {
      expect(findAprsMemoryIndex(channels, excludedChannelId: 1), 2);
      expect(findAprsMemoryIndex(channels, excludedChannelId: 2), 1);
    });

    test('returns null when no safe APRS memory exists', () {
      expect(
        findAprsMemoryIndex(
          [channels.first, channels[1]],
          excludedChannelId: 1,
        ),
        isNull,
      );
    });
  });

  group('APRS-on-B voice VFO selection', () {
    test('selects A whenever B APRS mode is not already dual-channel A-selected', () {
      expect(needsAprsBVoiceVfoSelection(0), isTrue);
      expect(needsAprsBVoiceVfoSelection(2), isTrue);
      expect(needsAprsBVoiceVfoSelection(3), isTrue);
      expect(needsAprsBVoiceVfoSelection(1), isFalse);
    });
  });

  group('APRS-on-B backup restoration guard', () {
    test('restores only while the APRS channel still occupies B', () {
      expect(
        canRestoreAprsBBackup(currentBChannelId: 7, aprsChannelId: 7),
        isTrue,
      );
      expect(
        canRestoreAprsBBackup(currentBChannelId: 8, aprsChannelId: 7),
        isFalse,
      );
      expect(
        canRestoreAprsBBackup(currentBChannelId: null, aprsChannelId: 7),
        isFalse,
      );
    });
  });
  group('APRS-on-B readback readiness', () {
    test('waits for Channels to arrive and for B to be indexable', () {
      for (final input in <Map<String, Object>>[
        {'available': false, 'count': 0, 'index': 0},
        {'available': true, 'count': 0, 'index': 0},
        {'available': true, 'count': 2, 'index': 2},
        {'available': true, 'count': 2, 'index': -1},
      ]) {
        expect(
          isAprsBModeReadbackReady(
            channelsAvailable: input['available']! as bool,
            channelCount: input['count']! as int,
            channelBIndex: input['index']! as int,
          ),
          isFalse,
        );
      }
    });

    test('accepts a populated list with a valid B index', () {
      expect(
        isAprsBModeReadbackReady(
          channelsAvailable: true,
          channelCount: 2,
          channelBIndex: 1,
        ),
        isTrue,
      );
    });
  });

  group('APRS-on-B assignment readback', () {
    test('recognizes the previous B slot while the requested change is pending', () {
      expect(
        isAprsBModeAssignmentPending(
          expectedBIndex: 4,
          previousBIndex: 2,
          currentBIndex: 2,
        ),
        isTrue,
      );
    });

    test('does not treat a different B slot as a pending readback', () {
      expect(
        isAprsBModeAssignmentPending(
          expectedBIndex: 4,
          previousBIndex: 2,
          currentBIndex: 3,
        ),
        isFalse,
      );
    });

    test('does not report pending when no write is outstanding', () {
      expect(
        isAprsBModeAssignmentPending(
          expectedBIndex: null,
          previousBIndex: 2,
          currentBIndex: 2,
        ),
        isFalse,
      );
    });
  });

}
