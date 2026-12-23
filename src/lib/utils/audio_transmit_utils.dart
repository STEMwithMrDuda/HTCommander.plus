import 'dart:typed_data';

/// Applies peak normalization with 15% headroom, then the operator's volume
/// setting, to signed 16-bit little-endian mono PCM for radio transmission.
///
/// The headroom reduces digital clipping risk. It cannot correct distortion
/// already present in the source or guarantee the radio's analogue audio path
/// will not overload.
Uint8List normalizePcm16ForRadio(
  Uint8List pcm, {
  required int volumePercent,
}) {
  if (pcm.length.isOdd) {
    throw const FormatException('PCM data must contain complete 16-bit samples.');
  }
  final volume = volumePercent.clamp(0, 100) / 100.0;
  final data = ByteData.sublistView(pcm);
  var peak = 0;
  for (var offset = 0; offset < pcm.length; offset += 2) {
    final sample = data.getInt16(offset, Endian.little);
    final magnitude = sample == -32768 ? 32768 : sample.abs();
    if (magnitude > peak) peak = magnitude;
  }
  final gain = peak == 0 ? 0.0 : (32767 * 0.85 / peak) * volume;
  final output = Uint8List(pcm.length);
  final out = ByteData.sublistView(output);
  for (var offset = 0; offset < pcm.length; offset += 2) {
    final sample = data.getInt16(offset, Endian.little);
    final adjusted = (sample * gain).round().clamp(-32768, 32767).toInt();
    out.setInt16(offset, adjusted, Endian.little);
  }
  return output;
}
