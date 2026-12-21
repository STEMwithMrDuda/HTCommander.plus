/*
Original HTCommander.plus Plus integration: Nick Duda, N9ASE.
Covered by the repository's PLUS-LICENSE.
HTCommander upstream code remains under its original Apache License 2.0.
*/

/// Returns whether [frequencyHz] is inside a radio-reported FM transmit/receive
/// capability range. This checks hardware capability only; it deliberately
/// does not encode amateur-radio band plans or licensing restrictions.
bool isAprsFrequencyWithinRadioCapability(
  int frequencyHz,
  Object? reportedRanges,
) {
  if (frequencyHz <= 0 || reportedRanges is! List) return false;
  for (final range in reportedRanges) {
    if (range is! Map) continue;
    final lowHz = (range['lowHz'] as num?)?.toInt();
    final highHz = (range['highHz'] as num?)?.toInt();
    final mode = (range['mod'] as num?)?.toInt();
    // Radio capability code 2 means FM receive/transmit. RX-only ranges are
    // insufficient for an APRS channel that must also transmit.
    if (lowHz != null &&
        highHz != null &&
        mode == 2 &&
        frequencyHz >= lowHz &&
        frequencyHz <= highHz) {
      return true;
    }
  }
  return false;
}
