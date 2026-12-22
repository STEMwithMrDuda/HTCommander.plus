import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/hamlib/wav_file.dart';

Uint8List _formatChunk({
  int format = 1,
  int channels = 1,
  int sampleRate = 32000,
  int bitsPerSample = 16,
  int? blockAlign,
  int? byteRate,
}) {
  final int align = blockAlign ?? channels * (bitsPerSample ~/ 8);
  final bytes = Uint8List(16);
  final data = ByteData.sublistView(bytes);
  data.setUint16(0, format, Endian.little);
  data.setUint16(2, channels, Endian.little);
  data.setUint32(4, sampleRate, Endian.little);
  data.setUint32(8, byteRate ?? sampleRate * align, Endian.little);
  data.setUint16(12, align, Endian.little);
  data.setUint16(14, bitsPerSample, Endian.little);
  return bytes;
}

Uint8List _chunk(String id, List<int> payload, {int? declaredSize}) {
  final bytes = Uint8List(8 + payload.length + (payload.length & 1));
  bytes.setRange(0, 4, id.codeUnits);
  ByteData.sublistView(bytes).setUint32(
    4,
    declaredSize ?? payload.length,
    Endian.little,
  );
  bytes.setRange(8, 8 + payload.length, payload);
  return bytes;
}

Uint8List _wave(List<Uint8List> chunks, {int? declaredRiffSize}) {
  final int bodyLength = 4 + chunks.fold<int>(0, (n, c) => n + c.length);
  final bytes = Uint8List(8 + bodyLength);
  bytes.setRange(0, 4, 'RIFF'.codeUnits);
  ByteData.sublistView(bytes).setUint32(
    4,
    declaredRiffSize ?? bodyLength,
    Endian.little,
  );
  bytes.setRange(8, 12, 'WAVE'.codeUnits);
  var position = 12;
  for (final chunk in chunks) {
    bytes.setRange(position, position + chunk.length, chunk);
    position += chunk.length;
  }
  return bytes;
}

void main() {
  late Directory directory;
  late String path;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('wav-file-test-');
    path = '${directory.path}${Platform.pathSeparator}recording.wav';
  });

  tearDown(() => directory.delete(recursive: true));

  test('round-trips PCM16 recordings written by WavFile', () {
    final samples = Int16List.fromList([-32768, -1, 0, 1, 32767]);
    final parameters = WavParams()..sampleRate = 32000;

    WavFile.write(path, samples, parameters);
    final (decoded, decodedParameters) = WavFile.read(path);

    expect(decoded, samples);
    expect(decodedParameters.sampleRate, 32000);
    expect(decodedParameters.numChannels, 1);
    expect(decodedParameters.bitsPerSample, 16);
  });

  test('skips odd-sized chunks and accepts data before fmt', () {
    final data = ByteData(4)
      ..setInt16(0, -1200, Endian.little)
      ..setInt16(2, 2300, Endian.little);
    File(path).writeAsBytesSync(
      _wave([
        _chunk('JUNK', [1, 2, 3]),
        _chunk('data', data.buffer.asUint8List()),
        _chunk('fmt ', _formatChunk()),
        _chunk('LIST', [4, 5, 6, 7, 8]),
      ]),
    );

    final (samples, parameters) = WavFile.read(path);
    expect(samples, [-1200, 2300]);
    expect(parameters.sampleRate, 32000);
  });

  test('converts unsigned PCM8 to signed PCM16', () {
    File(path).writeAsBytesSync(
      _wave([
        _chunk('fmt ', _formatChunk(bitsPerSample: 8)),
        _chunk('data', [0, 128, 255]),
      ]),
    );

    final (samples, parameters) = WavFile.read(path);
    expect(samples, [-32768, 0, 32512]);
    expect(parameters.bitsPerSample, 8);
  });

  test('down-mixes interleaved stereo PCM16 to mono', () {
    final data = ByteData(8)
      ..setInt16(0, -1000, Endian.little)
      ..setInt16(2, 3000, Endian.little)
      ..setInt16(4, 1000, Endian.little)
      ..setInt16(6, 3000, Endian.little);
    File(path).writeAsBytesSync(
      _wave([
        _chunk('fmt ', _formatChunk(channels: 2, byteRate: 128000, blockAlign: 4)),
        _chunk('data', data.buffer.asUint8List()),
      ]),
    );

    final (samples, parameters) = WavFile.read(path);
    expect(samples, [1000, 2000]);
    expect(parameters.numChannels, 2);
  });

  test('rejects truncated headers, invalid RIFF extents and missing chunks', () {
    File(path).writeAsBytesSync([1, 2, 3, 4]);
    expect(() => WavFile.read(path), throwsFormatException);

    File(path).writeAsBytesSync(
      _wave([_chunk('fmt ', _formatChunk())], declaredRiffSize: 4096),
    );
    expect(() => WavFile.read(path), throwsFormatException);

    File(path).writeAsBytesSync(_wave([_chunk('data', [0, 0])]));
    expect(() => WavFile.read(path), throwsFormatException);

    File(path).writeAsBytesSync(_wave([_chunk('fmt ', _formatChunk())]));
    expect(() => WavFile.read(path), throwsFormatException);
  });

  test('rejects malformed chunk lengths and sample-frame alignment', () {
    File(path).writeAsBytesSync(
      _wave([
        _chunk('fmt ', _formatChunk()),
        _chunk('data', [0, 0], declaredSize: 8),
      ]),
    );
    expect(() => WavFile.read(path), throwsFormatException);

    File(path).writeAsBytesSync(
      _wave([
        _chunk('fmt ', _formatChunk()),
        _chunk('data', [0]),
      ]),
    );
    expect(() => WavFile.read(path), throwsFormatException);

    File(path).writeAsBytesSync(
      _wave([
        _chunk('fmt ', _formatChunk(blockAlign: 1)),
        _chunk('data', [0, 0]),
      ]),
    );
    expect(() => WavFile.read(path), throwsFormatException);
  });

  test('rejects unsupported and unsafe PCM format metadata', () {
    File(path).writeAsBytesSync(
      _wave([
        _chunk('fmt ', _formatChunk(format: 3)),
        _chunk('data', [0, 0]),
      ]),
    );
    expect(() => WavFile.read(path), throwsUnsupportedError);

    File(path).writeAsBytesSync(
      _wave([
        _chunk('fmt ', _formatChunk(channels: 0)),
        _chunk('data', [0, 0]),
      ]),
    );
    expect(() => WavFile.read(path), throwsFormatException);

    File(path).writeAsBytesSync(
      _wave([
        _chunk('fmt ', _formatChunk(sampleRate: 1)),
        _chunk('data', [0, 0]),
      ]),
    );
    expect(() => WavFile.read(path), throwsFormatException);

    File(path).writeAsBytesSync(
      _wave([
        _chunk('fmt ', _formatChunk(bitsPerSample: 24)),
        _chunk('data', [0, 0, 0]),
      ]),
    );
    expect(() => WavFile.read(path), throwsUnsupportedError);
  });

  test('rejects files above the input safety limit before reading', () async {
    final RandomAccessFile file = await File(path).open(mode: FileMode.write);
    await file.setPosition(64 * 1024 * 1024);
    await file.writeByte(0);
    await file.close();

    expect(() => WavFile.read(path), throwsUnsupportedError);
  });

  test('duration calculation rejects a zero or negative sample rate', () {
    expect(
      () => WavFile.getDuration(Int16List(10), 0),
      throwsArgumentError,
    );
    expect(
      () => WavFile.getDuration(Int16List(10), -1),
      throwsArgumentError,
    );
  });
}
