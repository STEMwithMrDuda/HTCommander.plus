import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/utils/audio_transmit_utils.dart';

void main() {
  Uint8List pcm(List<int> samples) {
    final bytes = Uint8List(samples.length * 2);
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i < samples.length; i++) {
      data.setInt16(i * 2, samples[i], Endian.little);
    }
    return bytes;
  }

  List<int> samples(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    return List.generate(bytes.length ~/ 2,
        (i) => data.getInt16(i * 2, Endian.little));
  }

  test('normalizes peak to 85 percent full scale', () {
    final result = samples(normalizePcm16ForRadio(
      pcm([1000, -2000, 500]),
      volumePercent: 100,
    ));
    expect(result[1], closeTo(-27852, 1));
    expect(result[0], closeTo(13926, 1));
  });

  test('volume slider attenuates normalized audio', () {
    final full = samples(normalizePcm16ForRadio(
      pcm([1000, -2000]), volumePercent: 100,
    ));
    final half = samples(normalizePcm16ForRadio(
      pcm([1000, -2000]), volumePercent: 50,
    ));
    expect(half[0], closeTo(full[0] / 2, 1));
    expect(half[1], closeTo(full[1] / 2, 1));
  });

  test('silence remains silent and zero volume mutes', () {
    expect(samples(normalizePcm16ForRadio(
      pcm([0, 0]), volumePercent: 100,
    )), [0, 0]);
    expect(samples(normalizePcm16ForRadio(
      pcm([12000, -12000]), volumePercent: 0,
    )), [0, 0]);
  });

  test('rejects incomplete 16-bit samples', () {
    expect(
      () => normalizePcm16ForRadio(
        Uint8List.fromList([1]),
        volumePercent: 100,
      ),
      throwsFormatException,
    );
  });
}
