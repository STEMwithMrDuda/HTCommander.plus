/*
Copyright 2026 Ylian Saint-Hilaire

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

   http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/

//
// wav_file.dart - WAV file reading and writing
//
// Ported from C# HamLib/WavFile.cs
//

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// WAV file parameters.
class WavParams {
  int sampleRate = 44100;
  int bitsPerSample = 16;
  int numChannels = 1;
}

/// Handles reading and writing of WAV audio files.
class WavFile {
  WavFile._();

  static const int _wavHeaderSize = 44;

  /// Write audio samples to a WAV file.
  static void write(String filename, Int16List samples, WavParams parameters) {
    final int dataSize = samples.length * 2;
    final int fileSize = _wavHeaderSize + dataSize - 8;

    final Uint8List out = Uint8List(_wavHeaderSize + dataSize);
    final ByteData bd = ByteData.view(out.buffer);

    // RIFF header
    out.setRange(0, 4, ascii.encode('RIFF'));
    bd.setInt32(4, fileSize, Endian.little);
    out.setRange(8, 12, ascii.encode('WAVE'));

    // fmt sub-chunk
    out.setRange(12, 16, ascii.encode('fmt '));
    bd.setInt32(16, 16, Endian.little); // Sub-chunk size (16 for PCM)
    bd.setInt16(20, 1, Endian.little); // Audio format (1 = PCM)
    bd.setInt16(22, parameters.numChannels, Endian.little);
    bd.setInt32(24, parameters.sampleRate, Endian.little);
    bd.setInt32(
      28,
      parameters.sampleRate *
          parameters.numChannels *
          parameters.bitsPerSample ~/
          8,
      Endian.little,
    ); // Byte rate
    bd.setInt16(
      32,
      parameters.numChannels * parameters.bitsPerSample ~/ 8,
      Endian.little,
    ); // Block align
    bd.setInt16(34, parameters.bitsPerSample, Endian.little);

    // data sub-chunk
    out.setRange(36, 40, ascii.encode('data'));
    bd.setInt32(40, dataSize, Endian.little);

    // Write sample data
    for (int i = 0; i < samples.length; i++) {
      bd.setInt16(_wavHeaderSize + i * 2, samples[i], Endian.little);
    }

    File(filename).writeAsBytesSync(out);
  }

  /// Read audio samples from a WAV file.
  ///
  /// Returns a record of the decoded samples and the file parameters.
  static const int _maxFileBytes = 64 * 1024 * 1024;
  static const int _maxDecodedFrames = 16 * 1024 * 1024;

  /// Read PCM WAV audio and down-mix it to mono.
  ///
  /// RIFF chunk boundaries and PCM format metadata are validated before any
  /// sample buffer is allocated. The file and decoded-frame limits keep
  /// malformed or unexpectedly large recordings from exhausting memory.
  static (Int16List samples, WavParams parameters) read(String filename) {
    final File file = File(filename);
    final int fileLength = file.lengthSync();
    if (fileLength > _maxFileBytes) {
      throw UnsupportedError('WAV file exceeds the 64 MiB safety limit');
    }
    if (fileLength < 12) {
      throw const FormatException('Not a valid WAV file (truncated RIFF header)');
    }

    final Uint8List bytes = file.readAsBytesSync();
    if (bytes.length > _maxFileBytes) {
      throw UnsupportedError('WAV file exceeds the 64 MiB safety limit');
    }
    final ByteData data = ByteData.sublistView(bytes);

    void requireRange(int offset, int length, String field) {
      if (offset < 0 ||
          length < 0 ||
          offset > bytes.length - length) {
        throw FormatException('Truncated WAV file while reading ' + field);
      }
    }

    String readTag(int offset) {
      requireRange(offset, 4, 'chunk identifier');
      return String.fromCharCodes(bytes, offset, offset + 4);
    }

    int readUint16(int offset) {
      requireRange(offset, 2, '16-bit field');
      return data.getUint16(offset, Endian.little);
    }

    int readUint32(int offset) {
      requireRange(offset, 4, '32-bit field');
      return data.getUint32(offset, Endian.little);
    }

    if (readTag(0) != 'RIFF') {
      throw const FormatException('Not a valid WAV file (missing RIFF header)');
    }
    final int riffSize = readUint32(4);
    final int riffEnd = 8 + riffSize;
    if (riffSize < 4 || riffEnd > bytes.length || riffEnd < 12) {
      throw const FormatException('Invalid or truncated RIFF size');
    }
    if (readTag(8) != 'WAVE') {
      throw const FormatException('Not a valid WAV file (missing WAVE header)');
    }

    WavParams? parameters;
    int? dataOffset;
    int? dataSize;
    int position = 12;

    // Walk the declared RIFF extent, honoring every chunk length and its
    // required word-alignment byte. Some recorders put JUNK/LIST chunks before
    // fmt or data, and data is allowed to appear before fmt.
    while (position < riffEnd) {
      requireRange(position, 8, 'chunk header');
      final String chunkId = readTag(position);
      final int chunkSize = readUint32(position + 4);
      final int chunkStart = position + 8;
      final int chunkEnd = chunkStart + chunkSize;
      if (chunkEnd > riffEnd) {
        throw FormatException('Chunk ' + chunkId + ' extends beyond the RIFF boundary');
      }

      if (chunkId == 'fmt ' && parameters == null) {
        if (chunkSize < 16) {
          throw const FormatException('WAV fmt chunk is shorter than 16 bytes');
        }
        final int audioFormat = readUint16(chunkStart);
        if (audioFormat != 1) {
          throw UnsupportedError('Only integer PCM WAV format is supported');
        }

        final int channels = readUint16(chunkStart + 2);
        final int sampleRate = readUint32(chunkStart + 4);
        final int byteRate = readUint32(chunkStart + 8);
        final int blockAlign = readUint16(chunkStart + 12);
        final int bitsPerSample = readUint16(chunkStart + 14);

        if (channels < 1 || channels > 8) {
          throw const FormatException('WAV channel count must be between 1 and 8');
        }
        if (sampleRate < 1000 || sampleRate > 384000) {
          throw const FormatException('WAV sample rate is outside the supported range');
        }
        if (bitsPerSample != 8 && bitsPerSample != 16) {
          throw UnsupportedError(
            'Bits per sample ' + bitsPerSample.toString() + ' not supported',
          );
        }

        final int bytesPerSample = bitsPerSample ~/ 8;
        final int expectedBlockAlign = channels * bytesPerSample;
        if (blockAlign != expectedBlockAlign) {
          throw const FormatException('Invalid WAV block alignment');
        }
        if (byteRate != sampleRate * blockAlign) {
          throw const FormatException('Invalid WAV byte rate');
        }

        parameters = WavParams()
          ..numChannels = channels
          ..sampleRate = sampleRate
          ..bitsPerSample = bitsPerSample;
      } else if (chunkId == 'data' && dataOffset == null) {
        dataOffset = chunkStart;
        dataSize = chunkSize;
      }

      position = chunkEnd + (chunkSize & 1);
      if (position > riffEnd) {
        throw FormatException('Missing alignment byte after ' + chunkId + ' chunk');
      }
    }

    final WavParams? parsedParameters = parameters;
    final int? parsedDataOffset = dataOffset;
    final int? parsedDataSize = dataSize;
    if (parsedParameters == null) {
      throw const FormatException('Not a valid WAV file (missing fmt header)');
    }
    if (parsedDataOffset == null || parsedDataSize == null) {
      throw const FormatException('No data chunk found in WAV file');
    }

    final int bytesPerSample = parsedParameters.bitsPerSample ~/ 8;
    final int blockAlign = parsedParameters.numChannels * bytesPerSample;
    if (parsedDataSize % blockAlign != 0) {
      throw const FormatException('WAV data size is not a whole number of sample frames');
    }
    final int frames = parsedDataSize ~/ blockAlign;
    if (frames > _maxDecodedFrames) {
      throw UnsupportedError('WAV recording exceeds the decoded-frame safety limit');
    }

    final Int16List samples = Int16List(frames);
    for (int frame = 0; frame < frames; frame++) {
      final int frameOffset = parsedDataOffset + frame * blockAlign;
      int sum = 0;
      for (int channel = 0; channel < parsedParameters.numChannels; channel++) {
        final int sampleOffset = frameOffset + channel * bytesPerSample;
        final int sample;
        if (parsedParameters.bitsPerSample == 16) {
          sample = data.getInt16(sampleOffset, Endian.little);
        } else {
          // WAV PCM8 is unsigned; convert its midpoint to signed PCM16.
          sample = (bytes[sampleOffset] - 128) * 256;
        }
        sum += sample;
      }
      samples[frame] = sum ~/ parsedParameters.numChannels;
    }

    return (samples, parsedParameters);
  }

  /// Get duration of a WAV file in seconds.
  static double getDuration(Int16List samples, int sampleRate) {
    if (sampleRate <= 0) {
      throw ArgumentError.value(sampleRate, 'sampleRate');
    }
    return samples.length / sampleRate;
  }
}
