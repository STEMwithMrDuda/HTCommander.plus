import 'dart:convert';

import '../models/station_info.dart';

/// Keeps per-station APRS authentication passwords out of ordinary
/// SharedPreferences-backed Stations metadata.
class StationAuthPasswordStore {
  StationAuthPasswordStore._();

  static const String settingName = 'StationsAuthPasswords';

  static String keyFor(StationInfo station) {
    final callsign = station.callsign.trim().toUpperCase();
    if (callsign.isEmpty) return '';
    final identity =
        '${station.stationType.index}|$callsign|${station.terminalProtocol.index}';
    return base64Url.encode(utf8.encode(identity));
  }

  static String _keyForMap(Map<dynamic, dynamic> station) {
    return keyFor(StationInfo.fromJson(Map<String, dynamic>.from(station)));
  }

  static Map<String, String> decode(Object? value) {
    Object? decoded = value;
    if (value is String) {
      if (value.isEmpty) return <String, String>{};
      try {
        decoded = jsonDecode(value);
      } on FormatException {
        return <String, String>{};
      }
    }
    if (decoded is! Map) return <String, String>{};
    return <String, String>{
      for (final entry in decoded.entries)
        if (entry.key.toString().isNotEmpty &&
            entry.value != null &&
            entry.value.toString().isNotEmpty)
          entry.key.toString(): entry.value.toString(),
    };
  }

  static Map<String, String> extractPasswords(Object? rawStations) {
    final result = <String, String>{};
    if (rawStations is! List) return result;
    for (final entry in rawStations) {
      if (entry is! Map) continue;
      final key = _keyForMap(entry);
      if (key.isEmpty) continue;
      final password =
          (entry['AuthPassword'] ??
                  entry['authPassword'] ??
                  entry['password'])
              ?.toString();
      if (password != null && password.isNotEmpty && password != 'null') {
        result[key] = password;
      }
    }
    return result;
  }

  static List<Object?> sanitize(Object? rawStations) {
    if (rawStations is! List) return <Object?>[];
    return rawStations.map((entry) {
      if (entry is! Map) return entry;
      final map = Map<String, dynamic>.from(entry);
      map.removeWhere(
        (key, value) =>
            const {'authpassword', 'password'}.contains(key.toLowerCase()),
      );
      return map;
    }).toList(growable: false);
  }

  static List<Map<String, dynamic>> hydrate(
    Object? rawStations,
    Map<String, String> secrets,
  ) {
    if (rawStations is! List) return <Map<String, dynamic>>[];
    return rawStations.whereType<Map>().map((entry) {
      final map = Map<String, dynamic>.from(entry);
      final password = secrets[_keyForMap(map)];
      if (password != null && password.isNotEmpty) {
        map['AuthPassword'] = password;
      }
      return map;
    }).toList(growable: false);
  }

  static Map<String, String> collect(Iterable<StationInfo> stations) {
    final result = <String, String>{};
    for (final station in stations) {
      final key = keyFor(station);
      final password = station.authPassword?.trim() ?? '';
      if (key.isNotEmpty && password.isNotEmpty) result[key] = password;
    }
    return result;
  }
}
