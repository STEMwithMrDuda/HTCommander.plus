/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0
*/

/// Shared WXBOT command vocabulary used by Plus and Classic. Keeping the
/// message builder in one place prevents scheduled requests and manual
/// requests from drifting into different gateway syntax.
const List<int> wxBotAutoIntervals = [30, 60, 120, 240];

const List<String> wxBotTimeOptions = [
  'today',
  'tonight',
  'tomorrow',
  'tomorrow night',
  'monday',
  'monday night',
  'tuesday',
  'tuesday night',
  'wednesday',
  'wednesday night',
  'thursday',
  'thursday night',
  'friday',
  'friday night',
  'saturday',
  'saturday night',
  'sunday',
  'sunday night',
];

const List<String> wxBotReportOptions = [
  'brief',
  'full',
  'current',
  'metar',
  'cwop',
];

/// Returns a supported automatic request interval, or [fallback] for invalid
/// input. Fractional and non-finite values are rejected rather than rounded.
int normalizeWxBotAutoInterval(Object? value, {int fallback = 60}) {
  if (value is! num || !value.isFinite || value != value.roundToDouble()) {
    return fallback;
  }
  final interval = value.toInt();
  return wxBotAutoIntervals.contains(interval) ? interval : fallback;
}

/// Builds the APRS message body expected by WXBOT, or null for invalid input.
String? buildWxBotRequestMessage({
  required String location,
  required int timeIndex,
  required int reportIndex,
}) {
  final normalizedLocation = location.trim();
  if (normalizedLocation.isEmpty ||
      timeIndex < 0 ||
      timeIndex >= wxBotTimeOptions.length ||
      reportIndex < 0 ||
      reportIndex >= wxBotReportOptions.length) {
    return null;
  }
  return '$normalizedLocation ${wxBotTimeOptions[timeIndex]} ${wxBotReportOptions[reportIndex]}';
}
