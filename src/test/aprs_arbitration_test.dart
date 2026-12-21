/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
http://www.apache.org/licenses/LICENSE-2.0
*/

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/aprs_arbitration.dart';

void main() {
  test('suppresses APRS B while live status identifies voice A receiving', () {
    expect(
      shouldSuppressAprsBReceive(
        channelAId: 14,
        channelBId: 15,
        aprsChannelId: 15,
        currentChannelId: 14,
        isReceiving: true,
        isTransmitting: false,
      ),
      isTrue,
    );
  });

  test('does not suppress when B is the active receiving channel', () {
    expect(
      shouldSuppressAprsBReceive(
        channelAId: 14,
        channelBId: 15,
        aprsChannelId: 15,
        currentChannelId: 15,
        isReceiving: true,
        isTransmitting: false,
      ),
      isFalse,
    );
  });

  test('does not suppress legacy APRS-on-A, even during voice hold', () {
    expect(
      shouldSuppressAprsBReceive(
        channelAId: 15,
        channelBId: 14,
        aprsChannelId: 15,
        currentChannelId: 15,
        isReceiving: true,
        isTransmitting: false,
        isVoiceTransmitHeld: true,
      ),
      isFalse,
    );
  });

  test('does not suppress while idle or transmitting', () {
    expect(
      shouldSuppressAprsBReceive(
        channelAId: 14,
        channelBId: 15,
        aprsChannelId: 15,
        currentChannelId: 14,
        isReceiving: false,
        isTransmitting: false,
      ),
      isFalse,
    );
    expect(
      shouldSuppressAprsBReceive(
        channelAId: 14,
        channelBId: 15,
        aprsChannelId: 15,
        currentChannelId: 14,
        isReceiving: true,
        isTransmitting: true,
      ),
      isFalse,
    );
  });

  test('does not suppress APRS satellite or ambiguous same-channel setups', () {
    expect(
      shouldSuppressAprsBReceive(
        channelAId: 14,
        channelBId: 15,
        aprsChannelId: 15,
        currentChannelId: 14,
        isReceiving: true,
        isTransmitting: false,
        isAprsSatellite: true,
        isVoiceTransmitHeld: true,
      ),
      isFalse,
    );
    expect(
      shouldSuppressAprsBReceive(
        channelAId: 15,
        channelBId: 15,
        aprsChannelId: 15,
        currentChannelId: 15,
        isReceiving: true,
        isTransmitting: false,
      ),
      isFalse,
    );
  });

  test('does not suppress when APRS is not assigned to B', () {
    expect(
      shouldSuppressAprsBReceive(
        channelAId: 14,
        channelBId: 13,
        aprsChannelId: 15,
        currentChannelId: 14,
        isReceiving: true,
        isTransmitting: false,
      ),
      isFalse,
    );
  });

  test('suppresses APRS B while voice PTT hold is active even if status is stale', () {
    expect(
      shouldSuppressAprsBReceive(
        channelAId: 14,
        channelBId: 15,
        aprsChannelId: 15,
        currentChannelId: -1,
        isReceiving: false,
        isTransmitting: false,
        isVoiceTransmitHeld: true,
      ),
      isTrue,
    );
  });

  test('unknown APRS channel fails open', () {
    expect(
      shouldSuppressAprsBReceive(
        channelAId: 14,
        channelBId: 15,
        aprsChannelId: -1,
        currentChannelId: 14,
        isReceiving: true,
        isTransmitting: false,
      ),
      isFalse,
    );
  });

  test('radio position beacons stay disabled in APRS-on-B mode', () {
    expect(
      shouldRegisterRadioPositionBeacon(
        locationSharingRequested: true,
        channelAssignmentKnown: true,
        aprsAssignedToB: true,
      ),
      isFalse,
    );
  });

  test('radio position beacon registration waits for known channel assignment', () {
    expect(
      shouldRegisterRadioPositionBeacon(
        locationSharingRequested: true,
        channelAssignmentKnown: false,
        aprsAssignedToB: false,
      ),
      isFalse,
    );
  });

  test('normal radio position beacon registration is preserved', () {
    expect(
      shouldRegisterRadioPositionBeacon(
        locationSharingRequested: true,
        channelAssignmentKnown: true,
        aprsAssignedToB: false,
      ),
      isTrue,
    );
    expect(
      shouldRegisterRadioPositionBeacon(
        locationSharingRequested: false,
        channelAssignmentKnown: true,
        aprsAssignedToB: false,
      ),
      isFalse,
    );
  });
  group('receive-follow arbitration', () {
    test('follows voice reception on VFO A or B', () {
      expect(
        shouldFollowReceivedVfo(
          receivingVfo: 1,
          receivingChannelIsAprs: false,
        ),
        isTrue,
      );
      expect(
        shouldFollowReceivedVfo(
          receivingVfo: 2,
          receivingChannelIsAprs: false,
        ),
        isTrue,
      );
    });

    test('does not follow APRS reception on either VFO', () {
      expect(
        shouldFollowReceivedVfo(
          receivingVfo: 1,
          receivingChannelIsAprs: true,
        ),
        isFalse,
      );
      expect(
        shouldFollowReceivedVfo(
          receivingVfo: 2,
          receivingChannelIsAprs: true,
        ),
        isFalse,
      );
    });

    test('does not follow an invalid VFO index', () {
      expect(
        shouldFollowReceivedVfo(
          receivingVfo: 3,
          receivingChannelIsAprs: false,
        ),
        isFalse,
      );
    });
  });

  group('APRS hardware-TNC frame ownership', () {
    test('a queued continuation remains an in-progress frame', () {
      expect(
        isAprsTncFrameInProgress(
          aprsFragmentInFlight: false,
          aprsContinuationQueued: true,
        ),
        isTrue,
      );
    });

    test('a currently handed-off APRS fragment is in progress', () {
      expect(
        isAprsTncFrameInProgress(
          aprsFragmentInFlight: true,
          aprsContinuationQueued: false,
        ),
        isTrue,
      );
    });

    test('a fresh queued frame does not claim the transmitter', () {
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
