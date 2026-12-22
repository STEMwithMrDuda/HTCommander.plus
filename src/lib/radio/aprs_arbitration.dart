/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
*/

/// Keeps the APRS transmit interlock active across the acknowledgement gap
/// between fragments of one hardware-TNC frame.
bool isAprsTncFrameInProgress({
  required bool aprsFragmentInFlight,
  required bool aprsContinuationQueued,
}) {
  return aprsFragmentInFlight || aprsContinuationQueued;
}
