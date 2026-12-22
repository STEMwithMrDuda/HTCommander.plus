/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/aprs_arbitration.dart';

void main() {
  group('APRS hardware-TNC arbitration', () {
    test('reports a frame while an APRS fragment is in flight', () {
      expect(
        isAprsTncFrameInProgress(
          aprsFragmentInFlight: true,
          aprsContinuationQueued: false,
        ),
        isTrue,
      );
    });

    test('keeps the interlock active across a queued continuation', () {
      expect(
        isAprsTncFrameInProgress(
          aprsFragmentInFlight: false,
          aprsContinuationQueued: true,
        ),
        isTrue,
      );
    });

    test('does not block voice PTT for an unrelated queued frame', () {
      expect(
        isAprsTncFrameInProgress(
          aprsFragmentInFlight: false,
          aprsContinuationQueued: false,
        ),
        isFalse,
      );
    });
  });
}
