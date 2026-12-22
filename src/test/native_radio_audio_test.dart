// Copyright 2026 Ylian Saint-Hilaire - Apache 2.0
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/pcm_player.dart';
import 'package:htcommander/radio/radio.dart';
import 'package:htcommander/radio/radio_audio.dart';
import 'package:htcommander/radio/radio_models.dart';
import 'package:htcommander/sbc/radio_audio_codec.dart';
import 'package:htcommander/services/data_broker.dart';
import 'package:htcommander/services/data_broker_client.dart';

class _ListeningRadio extends Radio {
  _ListeningRadio() : super(deviceId: 9461, macAddress: 'AA:BB:CC:DD:EE:FF');

  @override
  bool isOnMuteChannel() => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a replacement start waits for stale setup cleanup', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final firstSetupStarted = Completer<void>();
    final secondSetupStarted = Completer<void>();
    final allowFirstSetup = Completer<void>();
    final allowSecondSetup = Completer<void>();
    var setupCount = 0;
    var releaseCount = 0;
    var connectAttempts = 0;

    for (final name in [
      'com.htcommander/bluetooth_classic_data',
      'com.htcommander/bluetooth_classic_audio',
      'com.htcommander/pcm_player_feed',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.htcommander/bluetooth_classic'),
      (call) async {
        switch (call.method) {
          case 'disconnectAudio':
          case 'configureNativeAudioPlayback':
            return true;
          case 'connectAudio':
            connectAttempts++;
            return true;
          case 'getNativeAudioPlaybackStats':
            return <String, Object>{'droppedSamples': 0, 'decodeErrors': 0};
          default:
            throw StateError('Unexpected Bluetooth method ${call.method}');
        }
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.htcommander/pcm_player'),
      (call) async {
        switch (call.method) {
          case 'setup':
            setupCount++;
            if (setupCount == 1) {
              firstSetupStarted.complete();
              await allowFirstSetup.future;
            } else if (setupCount == 2) {
              secondSetupStarted.complete();
              await allowSecondSetup.future;
            }
            return true;
          case 'release':
            releaseCount++;
            return true;
          default:
            return true;
        }
      },
    );

    final radio = _ListeningRadio();
    final broker = DataBrokerClient();
    final audio = RadioAudio(
      radio: radio,
      deviceId: radio.deviceId,
      macAddress: radio.macAddress,
    );
    addTearDown(() async {
      await audio.dispose();
      radio.dispose();
      broker.dispose();
      DataBroker.clearDevice(radio.deviceId);
      PcmPlayer.playbackTap = null;
      debugDefaultTargetPlatformOverride = null;
    });

    final firstStart = audio.start();
    await firstSetupStarted.future.timeout(const Duration(seconds: 5));
    await audio.stop();
    final secondStart = audio.start();
    allowFirstSetup.complete();

    await secondSetupStarted.future.timeout(const Duration(seconds: 10));
    await audio.stop();
    allowSecondSetup.complete();
    await Future.wait([firstStart, secondStart]).timeout(
      const Duration(seconds: 10),
    );

    expect(setupCount, 2);
    expect(releaseCount, 2);
    expect(connectAttempts, 0);
    expect(audio.isAudioEnabled, isFalse);
  });

  test('stop during PCM setup cannot resurrect the audio session', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final setupStarted = Completer<void>();
    final allowSetup = Completer<void>();
    final released = Completer<void>();
    var connectAttempts = 0;

    for (final name in [
      'com.htcommander/bluetooth_classic_data',
      'com.htcommander/bluetooth_classic_audio',
      'com.htcommander/pcm_player_feed',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.htcommander/bluetooth_classic'),
      (call) async {
        switch (call.method) {
          case 'disconnectAudio':
            return true;
          case 'connectAudio':
            connectAttempts++;
            return true;
          case 'configureNativeAudioPlayback':
            return true;
          case 'getNativeAudioPlaybackStats':
            return <String, Object>{'droppedSamples': 0, 'decodeErrors': 0};
          default:
            throw StateError('Unexpected Bluetooth method ${call.method}');
        }
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.htcommander/pcm_player'),
      (call) async {
        switch (call.method) {
          case 'setup':
            if (!setupStarted.isCompleted) setupStarted.complete();
            await allowSetup.future;
            return true;
          case 'release':
            if (!released.isCompleted) released.complete();
            return null;
          default:
            return true;
        }
      },
    );

    final radio = _ListeningRadio();
    final broker = DataBrokerClient();
    final audio = RadioAudio(
      radio: radio,
      deviceId: radio.deviceId,
      macAddress: radio.macAddress,
    );
    addTearDown(() async {
      await audio.dispose();
      radio.dispose();
      broker.dispose();
      DataBroker.clearDevice(radio.deviceId);
      PcmPlayer.playbackTap = null;
      debugDefaultTargetPlatformOverride = null;
    });

    final starting = audio.start();
    await setupStarted.future.timeout(const Duration(seconds: 5));
    await audio.stop();
    allowSetup.complete();
    await starting.timeout(const Duration(seconds: 10));

    await released.future.timeout(const Duration(seconds: 5));
    expect(audio.isAudioEnabled, isFalse);
    expect(connectAttempts, 0);
  });

  test('releases the native player when initial PCM setup fails', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var setupCount = 0;
    var releaseCount = 0;
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.htcommander/pcm_player'),
      (call) async {
        switch (call.method) {
          case 'setup':
            setupCount++;
            if (setupCount == 1) {
              throw StateError('simulated partial setup failure');
            }
            return true;
          case 'release':
            releaseCount++;
            return true;
          default:
            return true;
        }
      },
    );

    final player = PcmPlayer();
    addTearDown(() async {
      await player.release();
      debugDefaultTargetPlatformOverride = null;
    });

    await expectLater(
      player.setup(sampleRate: 32000, channelCount: 1),
      // Platform channels wrap errors thrown by the native/mock handler in a
      // PlatformException rather than preserving the original Dart exception.
      throwsA(isA<PlatformException>()),
    );
    await player.release();

    expect(releaseCount, 1);

    // The failed first owner must not remain in the shared ref-count. A new
    // owner can open and release the device normally.
    final replacementPlayer = PcmPlayer();
    await replacementPlayer.setup(sampleRate: 32000, channelCount: 1);
    await replacementPlayer.release();
    expect(setupCount, 2);
    expect(releaseCount, 2);
  });

  test(
    'Windows native RX mirrors PCM without feeding the speaker twice',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final controls = <Map<Object?, Object?>>[];
      var speakerFeeds = 0;
      for (final name in [
        'com.htcommander/bluetooth_classic_data',
        'com.htcommander/bluetooth_classic_audio',
        'com.htcommander/pcm_player_feed',
      ]) {
        messenger.setMockMethodCallHandler(
          MethodChannel(name),
          (_) async => null,
        );
      }
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.htcommander/bluetooth_classic'),
        (call) async {
          switch (call.method) {
            case 'configureNativeAudioPlayback':
              controls.add(Map<Object?, Object?>.from(call.arguments as Map));
              return true;
            case 'getNativeAudioPlaybackStats':
              return <String, Object>{'droppedSamples': 0, 'decodeErrors': 0};
            case 'connectAudio':
            case 'disconnectAudio':
              return true;
            default:
              throw StateError('Unexpected Bluetooth method ${call.method}');
          }
        },
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.htcommander/pcm_player'),
        (call) async {
          if (call.method == 'feed') speakerFeeds++;
          return true;
        },
      );
      final radio = _ListeningRadio()
        ..channels = [
          RadioChannelInfo(channelId: 0, name: 'Simplex', rxFreq: 146520000),
        ];
      final broker = DataBrokerClient();
      broker.dispatch(
        deviceId: 1,
        name: 'SelectedRadioDeviceId',
        data: radio.deviceId,
      );
      final audio = RadioAudio(
        radio: radio,
        deviceId: radio.deviceId,
        macAddress: radio.macAddress,
      );
      addTearDown(() async {
        await audio.dispose();
        radio.dispose();
        broker.dispose();
        DataBroker.clearDevice(radio.deviceId);
        PcmPlayer.playbackTap = null;
        debugDefaultTargetPlatformOverride = null;
      });
      final mirrored = Completer<void>();
      var mirrorSamples = 0;
      var consumerBytes = 0;
      final audioStarts = <Map>[];
      broker.subscribe(
        deviceId: radio.deviceId,
        name: 'AudioDataStart',
        callback: (_, _, data) => audioStarts.add(data as Map),
      );
      PcmPlayer.playbackTap = (pcm, rate, channels) {
        expect(rate, 32000);
        expect(channels, 1);
        mirrorSamples += pcm.length;
        if (mirrorSamples == 3072) mirrored.complete();
      };
      broker.subscribe(
        deviceId: radio.deviceId,
        name: 'AudioDataAvailable',
        callback: (_, _, data) {
          final frame = data as Map;
          consumerBytes += frame['length'] as int;
          expect(frame['channelName'], 'Simplex');
          expect(frame['frequencyHz'], 146520000);
        },
      );
      await audio.start();
      expect(audio.isAudioEnabled, isTrue);
      expect(controls.last['enabled'], isTrue);
      expect(controls.last['muted'], isFalse);

      final codec = RadioAudioCodec();
      final encoded = codec.encode(Uint8List(6144), isDataFrame: false).data;
      codec.dispose();
      ServicesBinding.instance.channelBuffers.push(
        'com.htcommander/bluetooth_classic_audio',
        const StandardMethodCodec().encodeSuccessEnvelope({
          'event': 'data',
          'address': radio.macAddress,
          'data': encoded,
        }),
        (_) {},
      );
      await mirrored.future.timeout(const Duration(seconds: 10));
      await pumpEventQueue();
      expect(mirrorSamples, 3072);
      expect(consumerBytes, 6144);
      expect(audioStarts.single['channelName'], 'Simplex');
      expect(audioStarts.single['frequencyHz'], 146520000);
      expect(speakerFeeds, 0);

      broker.dispatch(deviceId: radio.deviceId, name: 'SetMute', data: true);
      await pumpEventQueue();
      expect(controls.last['muted'], isTrue);
      await audio.stop();
      expect(controls.last['enabled'], isFalse);
    },
  );
}
