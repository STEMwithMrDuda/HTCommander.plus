/*
Original HTCommander.plus Plus integration: Nick Duda, N9ASE.
Covered by the repository's PLUS-LICENSE.
HTCommander upstream code remains under its original Apache License 2.0.
*/

int? _readWholeNumber(Object? value) {
  if (value is! num || !value.isFinite ||
      value != value.roundToDouble()) {
    return null;
  }
  return value.toInt();
}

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
    final lowHz = _readWholeNumber(range['lowHz']);
    final highHz = _readWholeNumber(range['highHz']);
    final mode = _readWholeNumber(range['mod']);
    // Radio capability code 2 means FM receive/transmit. RX-only ranges are
    // insufficient for an APRS channel that must also transmit.
    if (lowHz != null &&
        highHz != null &&
        mode == 2 &&
        lowHz > 0 &&
        highHz >= lowHz &&
        frequencyHz >= lowHz &&
        frequencyHz <= highHz) {
      return true;
    }
  }
  return false;
}
