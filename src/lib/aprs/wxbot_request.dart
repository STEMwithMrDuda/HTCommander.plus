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

/// Returns the configured APRS route using the same persisted format as
/// Classic: alternating route name and comma-separated path fields.
List<String>? wxBotRouteFromSettings(String routesValue, int selectedIndex) {
  if (routesValue.isEmpty) return null;
  final parts = routesValue.split('|');
  final routes = <List<String>>[];
  for (var i = 0; i + 1 < parts.length; i += 2) {
    if (parts[i].isEmpty) continue;
    routes.add([
      parts[i],
      ...parts[i + 1].split(',').where((part) => part.isNotEmpty),
    ]);
  }
  if (routes.isEmpty) return null;
  final index = selectedIndex >= 0 && selectedIndex < routes.length
      ? selectedIndex
      : 0;
  return routes[index];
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

/// Shared five-minute RF reply gate used by manual and automatic WXBOT sends.
const Duration wxBotReplyTimeout = Duration(minutes: 5);

int wxBotPendingUntil(DateTime now) =>
    now.add(wxBotReplyTimeout).millisecondsSinceEpoch;

bool isWxBotRequestPending(Object? value, DateTime now) =>
    value is num && value.isFinite &&
    value.toInt() > now.millisecondsSinceEpoch;

/// Automatic requests are RF-only and are skipped when any prerequisite is
/// missing. Manual requests may separately choose APRS-IS as a fallback.
bool canSendAutomaticWxBotRequest({
  required bool enabled,
  required bool pending,
  required String location,
  required int radioDeviceId,
  required bool allowTransmit,
  required bool radioLocked,
}) =>
    enabled && !pending && location.trim().isNotEmpty &&
    radioDeviceId > 0 && allowTransmit && !radioLocked;

/// Only a matching, incoming RF message from WXBOT releases an RF request.
bool isMatchingWxBotRfReply({
  required bool incoming,
  required bool fromAprsIs,
  required String source,
  required String addressee,
  required String localCallsign,
}) =>
    incoming &&
    !fromAprsIs &&
    _isWxBotCallsign(source) &&
    localCallsign.trim().isNotEmpty &&
    _wxBotPeerKey(addressee) == _wxBotPeerKey(localCallsign);

bool _isWxBotCallsign(String source) {
  final normalized = source.trim().toUpperCase();
  if (normalized == 'WXBOT') return true;
  const prefix = 'WXBOT-';
  if (!normalized.startsWith(prefix)) return false;
  final suffix = normalized.substring(prefix.length);
  final ssid = int.tryParse(suffix);
  return ssid != null &&
      ssid >= 0 &&
      ssid <= 15 &&
      suffix == ssid.toString();
}

String _wxBotPeerKey(String callsign) {
  final upper = callsign.trim().toUpperCase();
  return upper.endsWith('-0') ? upper.substring(0, upper.length - 2) : upper;
}


/// Plus is deliberately a single-radio interface. Automatic RF WXBOT requests
/// may use only the radio currently selected for Plus; they must not discover
/// and silently transmit through another connected radio.
int? selectedPlusWxBotRadioDeviceId({
  required int selectedRadioDeviceId,
  required bool selectedRadioConnected,
  required bool selectedRadioHasAprsChannel,
}) {
  if (selectedRadioDeviceId <= 0 ||
      !selectedRadioConnected ||
      !selectedRadioHasAprsChannel) {
    return null;
  }
  return selectedRadioDeviceId;
}
, caseSensitive: false)
        .hasMatch(source.trim()) &&
    localCallsign.trim().isNotEmpty &&
    _wxBotPeerKey(addressee) == _wxBotPeerKey(localCallsign);

String _wxBotPeerKey(String callsign) {
  final upper = callsign.trim().toUpperCase();
  return upper.endsWith('-0') ? upper.substring(0, upper.length - 2) : upper;
}


/// Plus is deliberately a single-radio interface. Automatic RF WXBOT requests
/// may use only the radio currently selected for Plus; they must not discover
/// and silently transmit through another connected radio.
int? selectedPlusWxBotRadioDeviceId({
  required int selectedRadioDeviceId,
  required bool selectedRadioConnected,
  required bool selectedRadioHasAprsChannel,
}) {
  if (selectedRadioDeviceId <= 0 ||
      !selectedRadioConnected ||
      !selectedRadioHasAprsChannel) {
    return null;
  }
  return selectedRadioDeviceId;
}
