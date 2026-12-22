/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License");
http://www.apache.org/licenses/LICENSE-2.0
*/

import 'dart:async' show Completer, unawaited;
import 'dart:convert';
import 'dart:io' show File, Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodCall;
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data_broker_client.dart';
import 'host_bridge.dart';
import 'secret_store.dart';
import 'station_auth_password_store.dart';

/// Callback type for data broker subscriptions.
/// Parameters: deviceId, name, data
typedef DataCallback = void Function(int deviceId, String name, Object? data);

/// The role a [DataBroker] plays in a multi-window (multi-process) session.
enum DataBrokerRole {
  /// Single window / no detached windows. Everything is process-local.
  standalone,

  /// Main window. Mirrors stored values to all detached windows and sends
  /// transient events only to windows with matching subscriptions.
  host,

  /// Detached window. Mirrors the host's data store (populated by a snapshot
  /// and kept up to date by forwarded dispatches) and forwards its own
  /// dispatches back to the host.
  client,
}

/// Converts a typed object into a JSON-safe map for cross-window transport.
typedef BrokerToJson = Map<String, dynamic> Function(Object? value);

/// Reconstructs a typed object from a JSON map received from another window.
typedef BrokerFromJson = Object? Function(Map<String, dynamic> json);

/// Pairs the encode/decode functions and the wire tag for a registered type.
class _BrokerSerializer {
  final String tag;
  final BrokerToJson toJson;
  final BrokerFromJson fromJson;

  const _BrokerSerializer(this.tag, this.toJson, this.fromJson);
}

/// A global data broker for dispatching and receiving data across components.
/// Supports device-specific and named data channels with optional persistence.
class DataBroker {
  /// Subscribe to all device IDs.
  static const int allDevices = -1;

  /// Subscribe to all names.
  static const String allNames = '*';

  /// Device-0 keys whose values are per-user secrets. These are persisted in
  /// the OS-native encrypted [SecretStore] instead of plaintext
  /// SharedPreferences, mirroring the C# `ISecretStore` approach. Loaded into
  /// memory at startup by [loadSecrets] (which also migrates any legacy
  /// plaintext copy written before encryption existed).
  static const Set<String> _secretKeys = {
    'RepeaterBookToken',
    'AgentApiToken',
    'MailServerPassword',
    'EchoLinkPassword',
    'EchoLinkProxyPassword',
    'WinlinkPassword',
    'AllStarWtToken',
    'AllStarPassword',
    'AllStarNodePassword',
    'webServerPassword',
    'AprsFiApiKey',
    'AprsIsPasscode',
    StationAuthPasswordStore.settingName,
    'homeAssistantPassword',
  };

  /// Secrets may only be loaded from persistent storage when an OS-native
  /// secure store is available. Web sessions can still use in-memory values,
  /// but must not read legacy plaintext browser preferences.
  // Secret keys must never fall back to plaintext SharedPreferences,
  // even when secure storage is supported but temporarily unreadable. They are
  // loaded only by loadSecrets() after a successful secure-store read/migration.
  static bool _canLoadPersistedValue(String name) =>
      !_secretKeys.contains(name);

  /// Singleton instance
  static final DataBroker _instance = DataBroker._internal();

  /// Get the singleton instance.
  static DataBroker get instance => _instance;

  /// Internal data store: (deviceId, name) -> value
  final Map<_DataKey, Object?> _dataStore = {};

  final Map<_DataKey, List<_Subscription>> _subscriptions = {};
  final Map<DataBrokerClient, List<_Subscription>> _clientSubscriptions = {};
  final Map<_DataKey, List<_Subscription>> _matchingSubscriptions = {};
  int _nextSubscriptionOrder = 0;

  /// Registered data handlers
  final Map<String, Object> _dataHandlers = {};

  /// SharedPreferences instance for persistence
  SharedPreferences? _prefs;

  /// Whether the broker has been initialized
  bool _initialized = false;

  /// The role this broker plays in a multi-window session.
  DataBrokerRole _role = DataBrokerRole.standalone;

  /// When true (the HTCommander-hosted web build), device-0 settings are neither
  /// read from nor written to local storage; instead they are seeded from, and
  /// forwarded to, the desktop host over the WebSocket bridge (see
  /// [onDevice0Write] and [applyHostDevice0]).
  bool _device0RemoteMode = false;

  /// Hosted web client only: invoked for every local device-0 write so the
  /// change can be forwarded to the desktop host. Set by the bridge wiring.
  static void Function(String name, Object? data)? onDevice0Write;

  /// Host only: push channels to each detached child window, keyed by windowId.
  /// Used to forward dispatches from the main window to detached windows.
  final Map<String, WindowMethodChannel> _childChannels = {};
  final Map<String, Set<_DataKey>> _childSubscriptions = {};

  /// Client only: the channel used to reach the host window.
  WindowMethodChannel? _clientToHost;

  /// Client only: the inbound push channel the host uses to reach this window.
  WindowMethodChannel? _clientInChannel;

  /// Client only: this window's own windowId.
  String? _selfWindowId;

  /// Host only: invoked when a detached window announces it is closing so the
  /// [WindowService] can drop it from its tracking. Set by the host.
  static void Function(String windowId)? onChildWindowDetached;

  /// Registered cross-window serializers keyed by runtime [Type].
  final Map<Type, _BrokerSerializer> _serializersByType = {};

  /// Registered cross-window serializers keyed by wire tag.
  final Map<String, _BrokerSerializer> _serializersByTag = {};

  /// Unidirectional channel name detached windows use to reach the host.
  static const String _hostChannelName = 'htcmd.broker.host';

  /// Unidirectional channel name the host uses to push data to a given window.
  static String _winChannelName(String windowId) =>
      'htcmd.broker.win.$windowId';

  /// Whether cross-window IPC is available on this platform.
  static bool get _ipcSupported {
    if (kIsWeb) return false;
    return Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  }

  /// The current multi-window role of the broker.
  static DataBrokerRole get role => _instance._role;

  /// Whether this broker is the authoritative host (main window).
  static bool get isHost => _instance._role == DataBrokerRole.host;

  /// Whether this broker is a detached client window.
  static bool get isClient => _instance._role == DataBrokerRole.client;

  /// Whether device-0 settings are proxied to the desktop host (hosted web
  /// build) instead of stored locally.
  static bool get device0RemoteMode => _instance._device0RemoteMode;

  /// Enables/disables device-0 remote mode (hosted web build). When enabled,
  /// device-0 values are not persisted to or read from local storage.
  static void setDevice0RemoteMode(bool enabled) {
    _instance._device0RemoteMode = enabled;
  }

  /// Applies a device-0 value received from the desktop host into the local
  /// store and notifies subscribers, without persisting it or forwarding it
  /// back to the host. Used by the hosted web client to seed/track settings.
  static void applyHostDevice0(String name, Object? data) {
    _instance._applyLocal(0, name, data, true);
  }

  /// Private constructor for singleton
  DataBroker._internal();

  /// File name of the shared_preferences store (Windows/Linux file backend).
  static const String _prefsFileName = 'shared_preferences.json';

  /// File name of the hourly backup copy of the preferences store.
  static const String _prefsBackupFileName = 'shared_preferences.backup.json';

  /// Minimum spacing between on-disk preference backups.
  static const Duration _prefsBackupInterval = Duration(hours: 1);

  // A tombstone prevents a failed legacy-preference cleanup from resurrecting
  // a credential that the user explicitly deleted.
  static const String _deletedSecretTombstone =
      '__HTCOMMANDER_SECRET_DELETED_7D3F6A1B__';

  /// Serializes backup replacements so concurrent secret migrations and
  /// periodic backups cannot race over the same destination/rollback files.
  static Future<void> _backupMutation = Future<void>.value();
  static int _backupTempSequence = 0;

  static File _newBackupTempFile(String directoryPath) {
    final int sequence = ++_backupTempSequence;
    return File(
      '$directoryPath${Platform.pathSeparator}shared_preferences.backup.$sequence.tmp',
    );
  }

  static bool _isValidPreferencesBackup(String contents) {
    try {
      return jsonDecode(contents) is Map;
    } on FormatException {
      return false;
    }
  }

  /// Recovers or clears a rollback copy left behind by an interrupted
  /// replacement. When a current backup exists, copy its contents over the
  /// rollback first so a failed delete cannot leave stale plaintext secrets.
  static Future<void> _recoverOrCleanBackupRollback(File backup) async {
    final rollback = File('${backup.path}.previous');
    if (!await rollback.exists()) return;
    if (!await backup.exists()) {
      await rollback.rename(backup.path);
      return;
    }

    final currentContents = await backup.readAsString();
    if (!_isValidPreferencesBackup(currentContents)) {
      final rollbackContents = await rollback.readAsString();
      if (_isValidPreferencesBackup(rollbackContents)) {
        // Prefer the last valid copy if an interrupted replacement left a
        // corrupt destination behind. The rollback remains recoverable if the
        // final rename itself fails.
        await backup.delete();
        await rollback.rename(backup.path);
      } else {
        debugPrint(
          'DataBroker: both preferences backup copies are invalid; retaining both for recovery',
        );
      }
      return;
    }

    // The destination is a valid current backup. Mirror it into the rollback
    // before deleting so a failed cleanup cannot retain stale plaintext.
    await rollback.writeAsString(currentContents, flush: true);
    await rollback.delete();
  }

  /// Runs a complete backup read/modify/write operation in sequence with
  /// other backup mutations, preventing stale concurrent replacements.
  static Future<void> _withBackupMutation(
    Future<void> Function() action,
  ) {
    final Future<void> previous = _backupMutation;
    final Completer<void> finished = Completer<void>();
    _backupMutation = finished.future;

    return () async {
      try {
        await previous;
        await action();
      } finally {
        finished.complete();
      }
    }();
  }

  /// Replaces a backup without deleting its last good copy first.
  ///
  /// POSIX rename atomically replaces an existing destination. On platforms
  /// where rename refuses to overwrite (notably Windows), retain the original
  /// under a rollback name until the staged file is in place. If that move
  /// fails, restore the original before propagating the error.
  static Future<void> _replaceBackupFile(File staged, File destination) async {
    try {
      await staged.rename(destination.path);
      await _recoverOrCleanBackupRollback(destination);
      return;
    } catch (_) {
      // Fall back to a rollback-assisted replacement on platforms that cannot
      // rename over an existing destination.
    }

    // Recover a prior interrupted replacement or clear a stale rollback
    // before moving the current destination into the rollback slot.
    await _recoverOrCleanBackupRollback(destination);
    final File rollback = File('${destination.path}.previous');
    final bool hadOriginal = await destination.exists();
    if (hadOriginal) await destination.rename(rollback.path);
    try {
      await staged.rename(destination.path);
    } catch (error, stackTrace) {
      if (hadOriginal && await rollback.exists()) {
        try {
          await rollback.rename(destination.path);
        } catch (restoreError) {
          debugPrint(
            'DataBroker: failed to restore previous backup after replacement error: $restoreError',
          );
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }

    await _recoverOrCleanBackupRollback(destination);
  }

  /// When the last successful preferences backup was written (host only).
  DateTime? _lastPrefsBackup;

  /// Initializes the data broker with persistent storage.
  /// Must be called once at app startup before using the broker.
  static Future<void> initialize() async {
    if (_instance._initialized) return;
    try {
      _instance._prefs = await SharedPreferences.getInstance();
    } on FormatException catch (e) {
      // A corrupted on-disk preferences store (e.g. the shared_preferences.json
      // file left in a half-written/garbage state by an unclean shutdown or
      // power loss) makes getInstance() throw and would otherwise prevent the
      // app from ever starting again -- even after an uninstall/reinstall,
      // since the file lives in the user's roaming app data. Recover by trying
      // the hourly backup copy first, and only falling back to a clean store.
      debugPrint('DataBroker: preferences store corrupted, recovering: $e');
      await _recoverCorruptPreferences();
    }
    _instance._initialized = true;
  }

  /// Loads encrypted secrets from the OS-native [SecretStore] into the in-memory
  /// store, and migrates any legacy plaintext copy (written before encryption
  /// existed) into the secret store. Call once right after [initialize] and
  /// before settings are first read. No-op on platforms without a secret store.
  static Future<void> loadSecrets() async {
    final broker = _instance;
    if (!SecretStore.isSupported) {
      await _migrateStationAuthPasswords(
        broker,
        secureStoreSupported: false,
      );
      return;
    }
    final secretsToScrubFromBackup = <String>{};
    for (final name in _secretKeys) {
      try {
        final SecretStoreReadResult readResult =
            await SecretStore.instance.readWithStatus(name);
        if (!readResult.succeeded) {
          // A locked/unavailable keychain is not the same as an absent key.
          // Do not let a stale plaintext preference overwrite a credential
          // that may still exist in secure storage.
          debugPrint(
            'DataBroker: secure read for $name failed; retaining legacy data without migration',
          );
          continue;
        }
        String? value = readResult.value;
        final legacyKey = 'databroker_$name';
        final prefs = broker._prefs;
        if (value == _deletedSecretTombstone) {
          // The tombstone is authoritative even if an old plaintext preference
          // or backup still exists. Never migrate that stale value back into
          // secure storage after the user explicitly deleted the credential.
          if (prefs == null) continue;
          if (prefs.containsKey(legacyKey)) {
            await prefs.remove(legacyKey);
          }
          if (!prefs.containsKey(legacyKey)) {
            secretsToScrubFromBackup.add(name);
          }
          continue;
        }
        final hasLegacyCopy = prefs?.containsKey(legacyKey) ?? false;
        final legacy = prefs?.getString(legacyKey);
        var legacyCopyCleared = true;

        if (value != null && value.isNotEmpty) {
          if (hasLegacyCopy && prefs != null) {
            await prefs.remove(legacyKey);
            legacyCopyCleared = !prefs.containsKey(legacyKey);
            if (!legacyCopyCleared) {
              debugPrint(
                'DataBroker: could not remove legacy plaintext $name; retaining its backup copy',
              );
            }
          }
        } else if (legacy != null && legacy.isNotEmpty) {
          // Migrate a plaintext value into the encrypted store, then drop it.
          value = legacy;
          final migrated = await SecretStore.instance.write(name, legacy);
          if (migrated) {
            if (hasLegacyCopy && prefs != null) {
              await prefs.remove(legacyKey);
              legacyCopyCleared = !prefs.containsKey(legacyKey);
            }
            if (!legacyCopyCleared) {
              debugPrint(
                'DataBroker: legacy plaintext $name remains; retaining its backup copy',
              );
            }
          } else {
            legacyCopyCleared = false;
            debugPrint(
              'DataBroker: keeping legacy $name until secure migration succeeds',
            );
          }
        }

        if (value != null && value.isNotEmpty) {
          broker._dataStore[_DataKey(0, name)] = value;
          if (legacyCopyCleared) secretsToScrubFromBackup.add(name);
        }
      } catch (e) {
        debugPrint('DataBroker: loadSecrets($name) failed: $e');
      }
    }
    await _migrateStationAuthPasswords(
      broker,
      secureStoreSupported: true,
    );
    // The hourly desktop backup is a raw copy of SharedPreferences. Remove
    // successfully migrated secrets there too, otherwise a later recovery can
    // silently restore their old plaintext values.
    await _scrubMigratedSecretsFromBackup(secretsToScrubFromBackup);
  }

  /// Migrates legacy nested Stations.AuthPassword fields into a secure map.
  /// On web, passwords are moved to session memory and only sanitized metadata
  /// is retained in browser preferences.
  static Future<void> _migrateStationAuthPasswords(
    DataBroker broker, {
    required bool secureStoreSupported,
  }) async {
    final prefs = broker._prefs;
    if (prefs == null) return;

    final storedStations = prefs.getString('databroker_Stations');
    Object? rawStations;
    if (storedStations != null && storedStations.startsWith('~~JSON:')) {
      final separator = storedStations.indexOf(':', 7);
      if (separator < 0) return;
      try {
        rawStations = jsonDecode(storedStations.substring(separator + 1));
      } on FormatException {
        debugPrint('DataBroker: Stations preference is malformed; retaining it');
        return;
      }
    }

    SecretStoreReadResult readResult = const SecretStoreReadResult(
      succeeded: true,
    );
    if (secureStoreSupported) {
      readResult = await SecretStore.instance.readWithStatus(
        StationAuthPasswordStore.settingName,
      );
    }
    if (!readResult.succeeded) {
      debugPrint(
        'DataBroker: secure read for station passwords failed; retaining legacy data',
      );
      return;
    }

    final deleted = readResult.value == _deletedSecretTombstone;
    final hasStoredSecretMap = readResult.value != null && !deleted;
    final existing = deleted
        ? <String, String>{}
        : StationAuthPasswordStore.decode(readResult.value);
    final legacy = StationAuthPasswordStore.extractPasswords(rawStations);

    // Standalone web builds historically persisted this secret map as a normal
    // string. Read it once into memory, then remove that browser-storage copy.
    if (!secureStoreSupported) {
      final legacyMap = prefs.getString(
        'databroker_${StationAuthPasswordStore.settingName}',
      );
      if (legacyMap != null) {
        existing.addAll(StationAuthPasswordStore.decode(legacyMap));
        await prefs.remove(
          'databroker_${StationAuthPasswordStore.settingName}',
        );
      }
    }

    if (secureStoreSupported &&
        legacy.isEmpty &&
        existing.isEmpty &&
        !deleted &&
        !hasStoredSecretMap) {
      return;
    }
    if (!secureStoreSupported && legacy.isEmpty && existing.isEmpty) return;

    final next = <String, String>{...legacy, ...existing};
    if (deleted) next.clear();
    if (secureStoreSupported && legacy.isNotEmpty && !deleted) {
      final written = await SecretStore.instance.write(
        StationAuthPasswordStore.settingName,
        jsonEncode(next),
      );
      if (!written) {
        debugPrint(
          'DataBroker: keeping embedded station passwords until secure migration succeeds',
        );
        return;
      }
    }

    broker._applyLocal(
      0,
      StationAuthPasswordStore.settingName,
      jsonEncode(next),
      true,
      persist: false,
    );

    if ((legacy.isNotEmpty || deleted) && rawStations is List) {
      try {
        await DataBroker.persistJsonSetting(
          'Stations',
          StationAuthPasswordStore.sanitize(rawStations),
        );
      } catch (e) {
        debugPrint(
          'DataBroker: failed to persist sanitized Stations metadata: $e',
        );
        return;
      }
    }

    if (secureStoreSupported &&
        (legacy.isNotEmpty || hasStoredSecretMap || deleted)) {
      await scrubAllStarNodeSecretsFromBackup({'Stations'});
    }
  }

  /// Removes migrated plaintext secret entries from the desktop preferences
  /// backup while preserving every unrelated setting.
  static Future<void> _scrubMigratedSecretsFromBackup(
    Set<String> secretNames,
  ) async {
    if (kIsWeb || secretNames.isEmpty) return;
    await _withBackupMutation(() async {
      try {
        final dir = await getApplicationSupportDirectory();
        final sep = Platform.pathSeparator;
        final backup = File('${dir.path}$sep$_prefsBackupFileName');
        await _recoverOrCleanBackupRollback(backup);
        if (!await backup.exists()) return;

        final decoded = jsonDecode(await backup.readAsString());
        if (decoded is! Map) return;
        final sanitized = Map<String, dynamic>.from(decoded);
        var changed = false;
        for (final name in secretNames) {
          final key = 'databroker_$name';
          if (sanitized.containsKey(key)) {
            sanitized.remove(key);
            changed = true;
          }
        }
        if (!changed) {
          await _recoverOrCleanBackupRollback(backup);
          return;
        }

        final tmp = _newBackupTempFile(dir.path);
        await tmp.writeAsString(jsonEncode(sanitized), flush: true);
        await _replaceBackupFile(tmp, backup);
      } catch (e) {
        debugPrint(
          'DataBroker: failed to scrub migrated secrets from backup: $e',
        );
      }
    });
  }

  /// Removes embedded AllStar and station credentials from structured records
  /// in the hourly SharedPreferences backup after secure-store migration.
  /// Other metadata and unrelated settings are preserved.
  static Future<void> scrubAllStarNodeSecretsFromBackup(
    Set<String> settingNames,
  ) async {
    if (kIsWeb || settingNames.isEmpty) return;
    await _withBackupMutation(() async {
      try {
        final dir = await getApplicationSupportDirectory();
        final sep = Platform.pathSeparator;
        final backup = File('${dir.path}$sep$_prefsBackupFileName');
        await _recoverOrCleanBackupRollback(backup);
        if (!await backup.exists()) return;

        final decoded = jsonDecode(await backup.readAsString());
        if (decoded is! Map) return;
        final sanitized = Map<String, dynamic>.from(decoded);
        var changed = false;
        for (final name in settingNames) {
          final key = 'databroker_$name';
          final raw = sanitized[key];
          if (raw is! String || !raw.startsWith('~~JSON:')) continue;
          final separator = raw.indexOf(':', 7);
          if (separator < 0) continue;
          final typeName = raw.substring(7, separator);
          final Object? value = jsonDecode(raw.substring(separator + 1));
          Object? scrubbed = value;
          if (value is List) {
            scrubbed = value.map((entry) {
              if (entry is! Map) return entry;
              final map = Map<String, dynamic>.from(entry);
              map.removeWhere(
                (key, value) => const {
                  'secret',
                  'authpassword',
                  'password',
                }.contains(key.toString().toLowerCase()),
              );
              return map;
            }).toList();
          } else if (value is Map) {
            final map = Map<String, dynamic>.from(value);
            map.removeWhere(
              (key, value) => const {
                'secret',
                'authpassword',
                'password',
              }.contains(key.toString().toLowerCase()),
            );
            scrubbed = map;
          }
          final encoded = '~~JSON:$typeName:${jsonEncode(scrubbed)}';
          if (encoded != raw) {
            sanitized[key] = encoded;
            changed = true;
          }
        }
        if (!changed) {
          await _recoverOrCleanBackupRollback(backup);
          return;
        }

        final tmp = _newBackupTempFile(dir.path);
        await tmp.writeAsString(jsonEncode(sanitized), flush: true);
        await _replaceBackupFile(tmp, backup);
      } catch (e) {
        debugPrint(
          'DataBroker: failed to scrub AllStar node secrets from backup: $e',
        );
      }
    });
  }

  /// Recovers from a corrupt preferences store: quarantine the bad main file,
  /// try to restore the hourly backup copy, and only if that is missing or also
  /// corrupt fall back to a clean store (device-0 settings reset to defaults).
  static Future<void> _recoverCorruptPreferences() async {
    // Move the corrupt main store aside so a fresh/restored one can take over.
    await _quarantineCorruptPreferences();

    // Prefer the last good backup over losing all settings.
    if (await _restoreBackupPreferences()) {
      try {
        _instance._prefs = await SharedPreferences.getInstance();
        // Don't immediately re-backup the just-restored data.
        _instance._lastPrefsBackup = DateTime.now();
        debugPrint('DataBroker: recovered preferences from backup');
        return;
      } on FormatException catch (e) {
        // The backup was also corrupt: set it aside and start clean below.
        debugPrint('DataBroker: backup preferences also corrupt: $e');
        await _quarantineCorruptPreferences();
      } catch (e) {
        debugPrint('DataBroker: failed to load restored backup: $e');
        await _quarantineCorruptPreferences();
      }
    }

    // Last resort: start clean rather than blocking startup.
    try {
      _instance._prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('DataBroker: preferences unavailable after reset: $e');
      _instance._prefs = null;
    }
  }

  /// Renames a corrupt `shared_preferences.json` to `.corrupt` so a fresh store
  /// is created on the next [SharedPreferences.getInstance] call. Only the
  /// Windows/Linux file backend can produce a parse error here; macOS, iOS,
  /// Android and web use native stores where the file is absent (no-op).
  static Future<void> _quarantineCorruptPreferences() async {
    if (kIsWeb) return;
    try {
      final dir = await getApplicationSupportDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$_prefsFileName');
      if (!await file.exists()) return;
      final backupPath = '${file.path}.corrupt';
      final backup = File(backupPath);
      if (await backup.exists()) await backup.delete();
      await file.rename(backupPath);
    } catch (e) {
      debugPrint('DataBroker: failed to quarantine preferences: $e');
    }
  }

  /// Copies the hourly backup copy over the (already quarantined) main store so
  /// the next [SharedPreferences.getInstance] loads the last good settings.
  /// Returns true only when a valid backup was restored in place.
  static Future<bool> _restoreBackupPreferences() async {
    if (kIsWeb) return false;
    try {
      final dir = await getApplicationSupportDirectory();
      final sep = Platform.pathSeparator;
      final backup = File('${dir.path}$sep$_prefsBackupFileName');
      await _recoverOrCleanBackupRollback(backup);
      if (!await backup.exists()) return false;
      final content = await backup.readAsString();
      // Only restore a backup that is itself valid JSON.
      try {
        jsonDecode(content);
      } on FormatException {
        return false;
      }
      final main = File('${dir.path}$sep$_prefsFileName');
      await main.writeAsString(content, flush: true);
      return true;
    } catch (e) {
      debugPrint('DataBroker: failed to restore backup preferences: $e');
      return false;
    }
  }

  /// Writes a backup copy of the preferences store at most once per hour. Called
  /// after device-0 writes (host/standalone only). Skips the copy when the main
  /// file is missing or not valid JSON so a good backup is never clobbered by a
  /// half-written or corrupt store.
  Future<void> _maybeBackupPreferences() async {
    if (kIsWeb) return;
    await _withBackupMutation(() async {
      final now = DateTime.now();
      final last = _lastPrefsBackup;
      if (last != null && now.difference(last) < _prefsBackupInterval) return;
      // Reserve the slot up front so bursts of writes trigger only one backup.
      _lastPrefsBackup = now;
      var succeeded = false;
      try {
        final dir = await getApplicationSupportDirectory();
        final sep = Platform.pathSeparator;
        final main = File('${dir.path}$sep$_prefsFileName');
        if (!await main.exists()) return;
        final content = await main.readAsString();
        // Never overwrite a good backup with a corrupt/partly-written main file.
        try {
          jsonDecode(content);
        } on FormatException {
          return;
        }
        // Stage a complete copy, then replace without discarding the last good backup.
        final tmp = _newBackupTempFile(dir.path);
        await tmp.writeAsString(content, flush: true);
        final backup = File('${dir.path}$sep$_prefsBackupFileName');
        await _replaceBackupFile(tmp, backup);
        succeeded = true;
      } catch (e) {
        debugPrint('DataBroker: failed to back up preferences: $e');
      } finally {
        // A failed/missing/corrupt source must not suppress retries for an hour.
        if (!succeeded && identical(_lastPrefsBackup, now)) {
          _lastPrefsBackup = last;
        }
      }
    });
  }

  /// Checks if the broker has been initialized.
  static bool get isInitialized => _instance._initialized;

  /// Saves a host-owned string setting before publishing it to other windows.
  /// Callers can acknowledge durable changes only after this future completes.
  static Future<void> persistStringSetting(String name, String value) async {
    final broker = _instance;
    if (isClient || device0RemoteMode) {
      throw StateError('Only the settings host can persist this setting');
    }
    await initialize();
    final prefs = broker._prefs;
    if (prefs == null) {
      throw StateError('Persistent settings are unavailable');
    }
    if (!await prefs.setString('databroker_$name', value)) {
      throw StateError('Unable to persist setting $name');
    }
    broker._applyLocal(0, name, value, true, persist: false);
    if (isHost) broker._forwardToChildren(0, name, value, true);
    unawaited(broker._maybeBackupPreferences());
  }

  /// Persists station metadata and its secure password map as one ordered update.
  /// The metadata is staged first, then the secure write is confirmed. If the
  /// secure write fails, the previous metadata value is restored before any
  /// in-memory publication occurs. Secret maps are never forwarded to clients.
  static Future<bool> persistStationsWithSecrets(
    Object stations,
    String secretJson,
  ) async {
    if (isClient || device0RemoteMode) {
      throw StateError('Only the local settings host can persist stations');
    }
    await initialize();
    final broker = _instance;
    final prefs = broker._prefs;
    if (prefs == null) {
      throw StateError('Persistent settings are unavailable');
    }

    if (SecretStore.isSupported) {
      final currentSecret = await SecretStore.instance.readWithStatus(
        StationAuthPasswordStore.settingName,
      );
      if (!currentSecret.succeeded) return false;
    }

    const key = 'databroker_Stations';
    final hadPrevious = prefs.containsKey(key);
    final previous = prefs.getString(key);
    final serialized =
        '~~JSON:${_getSerializableTypeName(stations.runtimeType)}:${jsonEncode(stations)}';
    if (!await prefs.setString(key, serialized)) return false;

    if (SecretStore.isSupported &&
        !await SecretStore.instance.write(
          StationAuthPasswordStore.settingName,
          secretJson,
        )) {
      var restored = false;
      try {
        if (hadPrevious && previous != null) {
          restored = await prefs.setString(key, previous);
        } else {
          restored = await prefs.remove(key);
        }
      } catch (e) {
        debugPrint('DataBroker: failed to roll back Stations metadata: $e');
      }
      if (!restored) {
        debugPrint(
          'DataBroker: secure station-password write failed and metadata rollback was incomplete',
        );
      }
      return false;
    }

    broker._applyLocal(
      0,
      StationAuthPasswordStore.settingName,
      secretJson,
      true,
      persist: false,
    );
    broker._applyLocal(0, 'Stations', stations, true, persist: false);
    if (isHost) broker._forwardToChildren(0, 'Stations', stations, true);
    unawaited(broker._maybeBackupPreferences());
    await scrubAllStarNodeSecretsFromBackup({'Stations'});
    return true;
  }

  /// Persists a JSON-serializable device-0 setting and publishes it only
  /// after SharedPreferences confirms the write. Use this for metadata whose
  /// secure credentials must not be deleted until the metadata is durable.
  static Future<void> persistJsonSetting(String name, Object value) async {
    final broker = _instance;
    if (isClient || device0RemoteMode) {
      throw StateError('Only the settings host can persist this setting');
    }
    await initialize();
    final prefs = broker._prefs;
    if (prefs == null) {
      throw StateError('Persistent settings are unavailable');
    }
    final serialized =
        '~~JSON:${_getSerializableTypeName(value.runtimeType)}:${jsonEncode(value)}';
    if (!await prefs.setString('databroker_$name', serialized)) {
      throw StateError('Unable to persist setting $name');
    }
    broker._applyLocal(0, name, value, true, persist: false);
    if (isHost) broker._forwardToChildren(0, name, value, true);
    unawaited(broker._maybeBackupPreferences());
  }

  /// Dispatches data to the broker, optionally storing it and notifying subscribers.
  ///
  /// [deviceId] - The device ID (use 0 for values that should persist).
  /// [name] - The name/key of the data.
  /// [data] - The data value.
  /// [store] - If true, the value is stored in the broker; if false, only broadcast.
  static void dispatch({
    required int deviceId,
    required String name,
    required Object? data,
    bool store = true,
    bool allowEmpty = false,
  }) {
    final broker = _instance;

    switch (broker._role) {
      case DataBrokerRole.standalone:
        broker._applyLocal(deviceId, name, data, store, allowEmpty: allowEmpty);
        break;
      case DataBrokerRole.host:
        // Keep mirrors current; transient events go only to interested windows.
        broker._applyLocal(deviceId, name, data, store, allowEmpty: allowEmpty);
        broker._forwardToChildren(deviceId, name, data, store);
        break;
      case DataBrokerRole.client:
        // Apply locally for immediate UI responsiveness, then forward to the
        // host so host-side handlers and the other windows are notified.
        broker._applyLocal(deviceId, name, data, store, allowEmpty: allowEmpty);
        broker._sendToHost(deviceId, name, data, store);
        break;
    }

    // Hosted web client: proxy device-0 settings to the desktop host instead of
    // keeping them local. Host-originated changes are applied via
    // [applyHostDevice0] (which bypasses [dispatch]), so this never loops.
    // Local-only settings (e.g. OutputVolume) stay on this side and are not
    // forwarded, so the host and browser keep independent values.
    if (broker._device0RemoteMode &&
        deviceId == 0 &&
        store &&
        !HostBridge.isLocalOnlySetting(name)) {
      onDevice0Write?.call(name, data);
    }
  }

  /// Stores a value (when [store] is true) and notifies matching subscribers.
  ///
  /// This is the process-local part of a dispatch, shared by every role. It
  /// never crosses a window boundary.
  void _applyLocal(
    int deviceId,
    String name,
    Object? data,
    bool store, {
    bool allowEmpty = false,
    bool persist = true,
  }) {
    if (store) {
      final key = _DataKey(deviceId, name);
      _dataStore[key] = data;

      // Persist to SharedPreferences if device 0. Only the host (or a
      // standalone window) owns persistence; clients rely on the host, and a
      // hosted web client proxies device 0 to the desktop host.
      if (persist &&
          deviceId == 0 &&
          _role != DataBrokerRole.client &&
          (!_device0RemoteMode || HostBridge.isLocalOnlySetting(name))) {
        if (_secretKeys.contains(name)) {
          if (SecretStore.isSupported) {
            _persistSecret(name, data);
          } else {
            // Never downgrade a credential to plaintext browser preferences.
            // It remains available in memory for this session only.
            debugPrint(
              'DataBroker: secure storage unavailable; not persisting $name',
            );
          }
        } else if (_prefs != null) {
          _persistValue(name, data, allowEmpty: allowEmpty);
          // Keep a rolling on-disk backup (throttled to once an hour) so a
          // corrupt store can be recovered on next launch. Fire-and-forget.
          unawaited(_maybeBackupPreferences());
        }
      }
    }

    for (final sub in _listenersFor(deviceId, name)) {
      try {
        sub.callback(deviceId, name, data);
      } catch (e) {
        // Swallow exceptions from callbacks to prevent broker failure
        debugPrint('DataBroker: Callback error for ($deviceId, $name): $e');
      }
    }
  }

  List<_Subscription> _listenersFor(int deviceId, String name) {
    final key = _DataKey(deviceId, name);
    final cached = _matchingSubscriptions[key];
    if (cached != null) return cached;
    final matches = <_Subscription>[];
    for (final candidate in _matchingKeys(deviceId, name)) {
      final bucket = _subscriptions[candidate];
      if (bucket != null) matches.addAll(bucket);
    }
    if (matches.isEmpty) return const [];
    matches.sort((a, b) => a.order.compareTo(b.order));
    // Never mutate cached lists: an in-flight dispatch owns its snapshot even
    // when a callback changes subscriptions or dispatches recursively.
    _matchingSubscriptions[key] = matches;
    return matches;
  }

  static Iterable<_DataKey> _matchingKeys(int deviceId, String name) sync* {
    yield _DataKey(deviceId, name);
    if (name != allNames) yield _DataKey(deviceId, allNames);
    if (deviceId != allDevices) {
      yield _DataKey(allDevices, name);
      if (name != allNames) yield const _DataKey(allDevices, allNames);
    }
  }

  /// Persists a secret to the OS-native encrypted [SecretStore] and removes any
  /// legacy plaintext copy so the value only ever lives encrypted at rest.
  void _persistSecret(String name, Object? data) {
    final value = data is String ? data : (data?.toString() ?? '');
    unawaited(_persistSecretSafely(name, value));
  }

  Future<void> _persistSecretSafely(String name, String value) async {
    try {
      final String storedValue =
          value.isEmpty ? _deletedSecretTombstone : value;
      final saved = await SecretStore.instance.write(name, storedValue);
      if (!saved) {
        debugPrint(
          'DataBroker: retaining legacy $name because secure persistence failed',
        );
        return;
      }
      final legacyKey = 'databroker_$name';
      final prefs = _prefs;
      if (prefs != null && prefs.containsKey(legacyKey)) {
        await prefs.remove(legacyKey);
        if (prefs.containsKey(legacyKey)) {
          // Keep the backup copy too; a later startup can retry cleanup.
          debugPrint(
            'DataBroker: legacy plaintext $name remains in preferences; retaining its backup copy',
          );
          return;
        }
      }
      await DataBroker._scrubMigratedSecretsFromBackup({name});
    } catch (e) {
      // A secure-store or plaintext-cleanup failure must never cause the only
      // recoverable copy to be discarded. Startup can retry the migration.
      debugPrint('DataBroker: _persistSecret($name) failed: $e');
    }
  }

  /// Persists a value to SharedPreferences.
  ///
  /// [allowEmpty] permits an intentional empty collection (e.g. the user
  /// deleting the last item in a list) to overwrite existing stored data,
  /// bypassing the guard that normally protects against init-race clobbering.
  void _persistValue(String name, Object? data, {bool allowEmpty = false}) {
    if (_prefs == null) return;

    final prefKey = 'databroker_$name';

    if (data == null) {
      _prefs!.remove(prefKey);
    } else if (data is int) {
      _prefs!.setInt(prefKey, data);
    } else if (data is double) {
      _prefs!.setDouble(prefKey, data);
    } else if (data is String) {
      _prefs!.setString(prefKey, data);
    } else if (data is bool) {
      _prefs!.setBool(prefKey, data);
    } else if (data is List<String>) {
      _prefs!.setStringList(prefKey, data);
    } else {
      // Serialize complex types as JSON with type marker
      try {
        final typeName = _getSerializableTypeName(data.runtimeType);
        final json = jsonEncode(data);

        // Safety check: prevent overwriting non-empty data with empty collection
        // during an initialization race. Skipped when the caller explicitly
        // intends the empty value (e.g. the user deleted the last list item).
        if (!allowEmpty && data is Iterable && data.isEmpty) {
          final existingValue = _prefs!.getString(prefKey);
          if (existingValue != null &&
              existingValue.startsWith('~~JSON:') &&
              existingValue.length > 20) {
            debugPrint('DataBroker: Blocked saving empty collection for $name');
            return;
          }
        }

        final serialized = '~~JSON:$typeName:$json';
        _prefs!.setString(prefKey, serialized);
      } catch (e) {
        debugPrint('DataBroker: Failed to serialize $name: $e');
      }
    }
  }

  /// Loads a value from SharedPreferences.
  T? _loadPersistedValue<T>(String name, T? defaultValue) {
    if (_prefs == null) return defaultValue;

    final prefKey = 'databroker_$name';

    // Handle primitive types. Read the raw stored value and convert numeric
    // types defensively: a value meant to be a double can be persisted as an
    // int (e.g. a whole number arriving as JSON via the web bridge is decoded
    // as int, then stored with setInt). Calling getDouble/getInt directly would
    // then throw "type 'int' is not a subtype of type 'double?'" because
    // SharedPreferences casts the cached value with `as double?`/`as int?`.
    if (_isType<T, int>()) {
      final raw = _prefs!.get(prefKey);
      if (raw is num) return raw.toInt() as T;
    } else if (_isType<T, double>()) {
      final raw = _prefs!.get(prefKey);
      if (raw is num) return raw.toDouble() as T;
    } else if (_isType<T, String>()) {
      final value = _prefs!.getString(prefKey);
      if (value != null && !value.startsWith('~~JSON:')) {
        return value as T;
      }
    } else if (_isType<T, bool>()) {
      final value = _prefs!.getBool(prefKey);
      if (value != null) return value as T;
    } else if (_isListOfStrings<T>()) {
      final value = _prefs!.getStringList(prefKey);
      if (value != null) return value as T;
    }

    // Try to load serialized JSON for complex types
    final stringValue = _prefs!.getString(prefKey);
    if (stringValue != null && stringValue.startsWith('~~JSON:')) {
      try {
        // Parse: "~~JSON:TypeName:actual_json"
        final firstColon = stringValue.indexOf(':', 7); // Start after "~~JSON:"
        if (firstColon > 0) {
          final json = stringValue.substring(firstColon + 1);
          final decoded = jsonDecode(json);
          if (decoded is T) {
            return decoded;
          }
        }
      } catch (e) {
        debugPrint('DataBroker: JSON deserialization failed for $name: $e');
      }
    }

    return defaultValue;
  }

  /// Loads a value from SharedPreferences without a known target type.
  ///
  /// Used by [getValueDynamic]. Returns the raw stored primitive, or a decoded
  /// object/collection for values serialized with the `~~JSON:` marker.
  Object? _loadPersistedValueDynamic(String name) {
    if (_prefs == null) return null;

    final prefKey = 'databroker_$name';
    final raw = _prefs!.get(prefKey);
    if (raw == null) return null;

    if (raw is String && raw.startsWith('~~JSON:')) {
      try {
        // Parse: "~~JSON:TypeName:actual_json"
        final firstColon = raw.indexOf(':', 7); // Start after "~~JSON:"
        if (firstColon > 0) {
          final json = raw.substring(firstColon + 1);
          return jsonDecode(json);
        }
      } catch (e) {
        debugPrint('DataBroker: JSON deserialization failed for $name: $e');
      }
      return null;
    }

    return raw;
  }

  /// Helper to check if T matches a specific type (including nullable).
  static bool _isType<T, U>() {
    return T == U || null is T && T.toString() == '$U?';
  }

  /// Helper to check if type is `List<String>`.
  static bool _isListOfStrings<T>() {
    return T.toString() == 'List<String>' || T.toString() == 'List<String>?';
  }

  /// Gets a friendly type name for serialization purposes.
  static String _getSerializableTypeName(Type type) {
    return type.toString();
  }

  /// Gets a value from the broker.
  ///
  /// [deviceId] - The device ID.
  /// [name] - The name/key of the data.
  /// [defaultValue] - The default value to return if not found or type mismatch.
  static T? getValue<T>(int deviceId, String name, [T? defaultValue]) {
    final broker = _instance;
    final key = _DataKey(deviceId, name);

    if (broker._dataStore.containsKey(key)) {
      final value = broker._dataStore[key];
      if (value is T) {
        return value;
      }
      // Try conversion for compatible types
      if (value != null && T != Object && T != dynamic) {
        try {
          if (T == double && value is int) {
            return value.toDouble() as T;
          }
          if (T == int && value is double) {
            return value.toInt() as T;
          }
        } catch (_) {
          // Conversion failed, return default
        }
      }
      return defaultValue;
    }

    // For device 0, try loading from SharedPreferences if not in memory
    if (deviceId == 0 &&
        broker._prefs != null &&
        _canLoadPersistedValue(name) &&
        (!broker._device0RemoteMode || HostBridge.isLocalOnlySetting(name))) {
      final loadedValue = broker._loadPersistedValue<T>(name, defaultValue);
      if (loadedValue != null) {
        // Cache in memory for subsequent access
        broker._dataStore[key] = loadedValue;
        return loadedValue;
      }
    }

    return defaultValue;
  }

  /// Gets a value from the broker as a dynamic object.
  static Object? getValueDynamic(
    int deviceId,
    String name, [
    Object? defaultValue,
  ]) {
    final broker = _instance;
    final key = _DataKey(deviceId, name);

    if (broker._dataStore.containsKey(key)) {
      return broker._dataStore[key];
    }

    // For device 0, try loading from SharedPreferences if not in memory.
    if (deviceId == 0 &&
        broker._prefs != null &&
        _canLoadPersistedValue(name) &&
        (!broker._device0RemoteMode || HostBridge.isLocalOnlySetting(name))) {
      final loadedValue = broker._loadPersistedValueDynamic(name);
      if (loadedValue != null) {
        // Cache in memory for subsequent access.
        broker._dataStore[key] = loadedValue;
        return loadedValue;
      }
    }

    return defaultValue;
  }

  /// Checks if a value exists in the broker.
  static bool hasValue(int deviceId, String name) {
    final key = _DataKey(deviceId, name);
    return _instance._dataStore.containsKey(key);
  }

  /// Removes a value from the broker.
  /// Returns true if the value was removed, false if it didn't exist.
  static bool removeValue(int deviceId, String name) {
    final broker = _instance;
    final key = _DataKey(deviceId, name);
    final removed = broker._dataStore.remove(key) != null;

    // Also remove from SharedPreferences if device 0
    if (deviceId == 0 &&
        broker._prefs != null &&
        (!broker._device0RemoteMode || HostBridge.isLocalOnlySetting(name))) {
      broker._prefs!.remove('databroker_$name');
    }
    // Hosted web client: proxy the removal to the desktop host (local-only
    // settings stay on this side).
    if (broker._device0RemoteMode &&
        deviceId == 0 &&
        !HostBridge.isLocalOnlySetting(name)) {
      onDevice0Write?.call(name, null);
    }

    return removed;
  }

  /// Gets all stored values for a specific device.
  static Map<String, Object?> getDeviceValues(int deviceId) {
    final result = <String, Object?>{};
    for (final entry in _instance._dataStore.entries) {
      if (entry.key.deviceId == deviceId) {
        result[entry.key.name] = entry.value;
      }
    }
    return result;
  }

  /// Clears all stored data for a specific device.
  static void clearDevice(int deviceId) {
    _instance._dataStore.removeWhere((key, _) => key.deviceId == deviceId);
  }

  /// Deletes all data for a specific device, dispatching null values to all
  /// subscribers before removing the data from storage.
  static void deleteDevice(int deviceId) {
    final keysToRemove = _instance._dataStore.keys
        .where((key) => key.deviceId == deviceId)
        .toList();

    // Dispatch null for each key to notify subscribers
    for (final key in keysToRemove) {
      dispatch(
        deviceId: key.deviceId,
        name: key.name,
        data: null,
        store: false,
      );
    }

    // Remove all values for the device from storage
    for (final key in keysToRemove) {
      _instance._dataStore.remove(key);
    }
  }

  /// Clears all stored data and subscriptions. Use with caution.
  static void reset() {
    _instance._dataStore.clear();
    _instance._subscriptions.clear();
    _instance._clientSubscriptions.clear();
    _instance._matchingSubscriptions.clear();
    _instance._sendSubscriptions();
  }

  /// Internal method to subscribe. Called by DataBrokerClient.
  static void subscribe(
    DataBrokerClient client,
    int deviceId,
    String name,
    DataCallback callback,
  ) {
    final broker = _instance;
    final key = _DataKey(deviceId, name);
    final subscription = _Subscription(
      client: client,
      deviceId: deviceId,
      name: name,
      callback: callback,
      order: broker._nextSubscriptionOrder++,
    );
    final isNewKey = !broker._subscriptions.containsKey(key);
    (broker._subscriptions[key] ??= []).add(subscription);
    (broker._clientSubscriptions[client] ??= []).add(subscription);
    broker._matchingSubscriptions.clear();
    if (isNewKey) broker._sendSubscriptions();
  }

  /// Internal method to unsubscribe all subscriptions for a client.
  static void unsubscribe(DataBrokerClient client) {
    _instance._removeSubscriptions(client);
  }

  /// Internal method to unsubscribe a specific subscription for a client.
  static void unsubscribeSpecific(
    DataBrokerClient client,
    int deviceId,
    String name,
  ) {
    _instance._removeSubscriptions(client, key: _DataKey(deviceId, name));
  }

  void _removeSubscriptions(DataBrokerClient client, {_DataKey? key}) {
    final owned = _clientSubscriptions[client];
    if (owned == null) return;
    var interestsChanged = false;
    owned.removeWhere((sub) {
      final subKey = _DataKey(sub.deviceId, sub.name);
      if (key != null && key != subKey) return false;
      final bucket = _subscriptions[subKey]!;
      bucket.remove(sub);
      if (bucket.isEmpty) {
        _subscriptions.remove(subKey);
        interestsChanged = true;
      }
      return true;
    });
    if (owned.isEmpty) _clientSubscriptions.remove(client);
    _matchingSubscriptions.clear();
    if (interestsChanged) _sendSubscriptions();
  }

  // ========== Data Handlers ==========

  /// Adds a data handler to the broker.
  /// Dispatches a "DataHandlerAdded" event on device 0 with the handler name.
  /// Returns true if added successfully, false if a handler with that name already exists.
  static bool addDataHandler(String name, Object handler) {
    if (name.isEmpty) {
      throw ArgumentError.notNull('name');
    }

    final broker = _instance;
    if (broker._dataHandlers.containsKey(name)) {
      return false;
    }

    broker._dataHandlers[name] = handler;
    dispatch(deviceId: 0, name: 'DataHandlerAdded', data: name, store: false);
    return true;
  }

  /// Gets a data handler by name.
  static T? getDataHandler<T>(String name) {
    if (name.isEmpty) return null;
    final handler = _instance._dataHandlers[name];
    if (handler is T) {
      return handler;
    }
    return null;
  }

  /// Gets a data handler by name as dynamic.
  static Object? getDataHandlerDynamic(String name) {
    if (name.isEmpty) return null;
    return _instance._dataHandlers[name];
  }

  /// Removes a data handler by name.
  /// Dispatches a "DataHandlerRemoved" event on device 0 with the handler name.
  /// Returns true if removed, false if not found.
  static bool removeDataHandler(String name) {
    if (name.isEmpty) return false;

    final handler = _instance._dataHandlers.remove(name);
    if (handler != null) {
      dispatch(
        deviceId: 0,
        name: 'DataHandlerRemoved',
        data: name,
        store: false,
      );
      return true;
    }
    return false;
  }

  /// Checks if a data handler with the specified name exists.
  static bool hasDataHandler(String name) {
    if (name.isEmpty) return false;
    return _instance._dataHandlers.containsKey(name);
  }

  /// Removes all data handlers.
  static void removeAllDataHandlers() {
    _instance._dataHandlers.clear();
  }

  // ========== Cross-window serialization ==========

  /// Registers a serializer so values of type [T] can be sent to and rebuilt in
  /// detached windows. Must be called on every process (host and clients)
  /// before any windows are attached.
  ///
  /// [tag] is a short, unique identifier written on the wire.
  static void registerSerializer<T>(
    String tag,
    Map<String, dynamic> Function(T value) toJson,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    final serializer = _BrokerSerializer(
      tag,
      (value) => toJson(value as T),
      (json) => fromJson(json),
    );
    _instance._serializersByType[T] = serializer;
    _instance._serializersByTag[tag] = serializer;
  }

  /// Encodes a broker value to a JSON string safe for the platform channel.
  /// Returns null if the value could not be encoded (e.g. no serializer for a
  /// custom type); the caller then skips forwarding that value.
  String? _encode(Object? value) {
    try {
      return jsonEncode(value, toEncodable: _toEncodable);
    } catch (e) {
      debugPrint('DataBroker: unable to encode value for transport: $e');
      return null;
    }
  }

  /// Decodes a JSON string received from another window back into broker data,
  /// reconstructing registered types via their serializers.
  Object? _decode(String? payload) {
    if (payload == null) return null;
    try {
      return jsonDecode(payload, reviver: _reviver);
    } catch (e) {
      debugPrint('DataBroker: unable to decode value from transport: $e');
      return null;
    }
  }

  Object? _toEncodable(Object? object) {
    if (object == null) return null;
    final serializer = _serializersByType[object.runtimeType];
    if (serializer != null) {
      return {'__t': serializer.tag, '__v': serializer.toJson(object)};
    }
    // Fall back to a plain toJson() if the object provides one. It will arrive
    // as a Map on the other side (consumers handle the Map form).
    try {
      final dynamic dyn = object;
      final result = dyn.toJson();
      if (result != null) return result;
    } catch (_) {
      // No toJson available.
    }
    throw UnsupportedError(
      'DataBroker: no serializer registered for ${object.runtimeType}',
    );
  }

  Object? _reviver(Object? key, Object? value) {
    if (value is Map && value.length == 2 && value.containsKey('__t')) {
      final tag = value['__t'];
      final serializer = tag is String ? _serializersByTag[tag] : null;
      if (serializer != null) {
        final inner = value['__v'];
        if (inner is Map<String, dynamic>) return serializer.fromJson(inner);
        if (inner is Map) {
          return serializer.fromJson(Map<String, dynamic>.from(inner));
        }
      }
    }
    return value;
  }

  /// PCM buffers bypass JSON; metadata and registered objects keep the
  /// existing JSON representation. StandardMethodCodec carries Uint8List.
  Map<String, Object?>? _encodeTransport(Object? value) {
    if (value is Uint8List) return {'bytes': value};
    Uint8List? bytes;
    if (value is Map<String, Object?> && value['data'] is Uint8List) {
      bytes = value['data'] as Uint8List;
      value = Map<String, Object?>.of(value)..remove('data');
    }
    final payload = _encode(value);
    if (payload == null && value != null) return null;
    return {'payload': payload, 'bytes': ?bytes};
  }

  Object? _decodeTransport(Map<String, Object?> args) {
    if (!args.containsKey('bytes')) {
      return _decode(args['payload'] as String?);
    }
    final bytes = args['bytes'] as Uint8List;
    if (!args.containsKey('payload')) return bytes;
    final metadata = _decode(args['payload'] as String?);
    if (metadata is! Map<String, dynamic>) {
      throw const FormatException('DataBroker: invalid PCM metadata');
    }
    return metadata..['data'] = bytes;
  }

  Map<String, Object?> _subscriptionMessage() => {
    'windowId': _selfWindowId,
    'subscriptions': [
      for (final key in _subscriptions.keys)
        {'deviceId': key.deviceId, 'name': key.name},
    ],
  };

  void _sendSubscriptions() {
    if (_role != DataBrokerRole.client || _clientToHost == null) return;
    _clientToHost!
        .invokeMethod('subscriptions', _subscriptionMessage())
        .catchError((Object e) {
          debugPrint('DataBroker: failed to forward subscriptions to host: $e');
          return null;
        });
  }

  void _updateChildSubscriptions(Map<String, Object?> args) {
    final windowId = args['windowId'] as String;
    final subscriptions = args['subscriptions'] as List;
    final keys = {
      for (final entry in subscriptions)
        _DataKey((entry as Map)['deviceId'] as int, entry['name'] as String),
    };
    registerChildWindow(windowId);
    _childSubscriptions[windowId] = keys;
  }

  // ========== Cross-window transport (host + client) ==========

  /// Promotes this broker to the authoritative host and starts listening for
  /// detached windows. Safe to call more than once; no-op off desktop.
  static Future<void> becomeHost() async {
    final broker = _instance;
    if (!_ipcSupported || broker._role == DataBrokerRole.host) return;
    broker._role = DataBrokerRole.host;
    try {
      final channel = WindowMethodChannel(
        _hostChannelName,
        mode: ChannelMode.unidirectional,
      );
      await channel.setMethodCallHandler(broker._onHostCall);
    } catch (e) {
      debugPrint('DataBroker: failed to start host channel: $e');
    }
  }

  /// Turns this broker into a detached client bound to the host window and
  /// registers the inbound push channel. Call [requestSnapshot] afterwards.
  static Future<void> becomeClient(String selfWindowId) async {
    final broker = _instance;
    if (!_ipcSupported) return;
    broker._role = DataBrokerRole.client;
    broker._selfWindowId = selfWindowId;
    broker._initialized = true;
    try {
      broker._clientToHost = WindowMethodChannel(
        _hostChannelName,
        mode: ChannelMode.unidirectional,
      );
      final inChannel = WindowMethodChannel(
        _winChannelName(selfWindowId),
        mode: ChannelMode.unidirectional,
      );
      broker._clientInChannel = inChannel;
      await inChannel.setMethodCallHandler(broker._onClientCall);
      broker._sendSubscriptions();
    } catch (e) {
      debugPrint('DataBroker: failed to start client channel: $e');
    }
  }

  /// Host only: registers a detached window so dispatches are forwarded to it.
  static void registerChildWindow(String windowId) {
    final broker = _instance;
    if (!_ipcSupported) return;
    broker._childChannels.putIfAbsent(
      windowId,
      () => WindowMethodChannel(
        _winChannelName(windowId),
        mode: ChannelMode.unidirectional,
      ),
    );
  }

  /// Host only: stops forwarding dispatches to a detached window.
  static void unregisterChildWindow(String windowId) {
    _instance._childChannels.remove(windowId);
    _instance._childSubscriptions.remove(windowId);
  }

  /// Client only: gracefully detaches this window from the host before its
  /// engine is torn down. Announces the close to the host (so the host stops
  /// forwarding dispatches to a channel whose engine is about to disappear —
  /// which can otherwise crash the whole application) and tears down this
  /// window's own broker channels. Safe to call more than once.
  static Future<void> shutdownClient() async {
    final broker = _instance;
    if (broker._role != DataBrokerRole.client) return;

    final channel = broker._clientToHost;
    final id = broker._selfWindowId;
    if (channel != null && id != null) {
      try {
        await channel.invokeMethod('detach', {'windowId': id});
      } catch (_) {
        // Host may already be gone; nothing more we can do.
      }
    }

    try {
      await broker._clientInChannel?.setMethodCallHandler(null);
    } catch (_) {
      // Ignore: the inbound handler may already be unregistered.
    }
    broker._clientInChannel = null;
    broker._clientToHost = null;
  }

  /// Client only: asks the host for a full snapshot of its data store and
  /// applies it locally. Retries briefly to tolerate host/child start-up races.
  static Future<void> requestSnapshot() async {
    final broker = _instance;
    final channel = broker._clientToHost;
    if (channel == null) return;
    for (var attempt = 0; attempt < 50; attempt++) {
      try {
        final result = await channel.invokeMethod<dynamic>(
          'snapshot',
          broker._subscriptionMessage(),
        );
        if (result is List) {
          for (final entry in result) {
            if (entry is Map) {
              final deviceId = entry['deviceId'] as int;
              final name = entry['name'] as String;
              final data = broker._decodeTransport(
                entry.cast<String, Object?>(),
              );
              broker._applyLocal(deviceId, name, data, true);
            }
          }
        }
        return;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    debugPrint('DataBroker: snapshot request timed out');
  }

  /// Host handler: services `dispatch` and `snapshot` calls from detached
  /// windows.
  Future<dynamic> _onHostCall(MethodCall call) async {
    switch (call.method) {
      case 'dispatch':
        final args = (call.arguments as Map).cast<String, Object?>();
        final deviceId = args['deviceId'] as int;
        final name = args['name'] as String;
        final store = args['store'] as bool? ?? true;
        final from = args['from'] as String?;
        final data = _decodeTransport(args);
        // Apply on the host (notifies host-side handlers and subscribers),
        // then forward to interested OTHER detached windows.
        _applyLocal(deviceId, name, data, store);
        _forwardToChildren(deviceId, name, data, store, exclude: from);
        return null;
      case 'snapshot':
        if (call.arguments != null) {
          _updateChildSubscriptions(
            (call.arguments as Map).cast<String, Object?>(),
          );
        }
        return _buildSnapshot();
      case 'subscriptions':
        _updateChildSubscriptions(
          (call.arguments as Map).cast<String, Object?>(),
        );
        return null;
      case 'detach':
        // A detached window is closing. Stop forwarding to it immediately so we
        // never invoke a method channel on an engine that is being destroyed.
        final args = (call.arguments as Map).cast<String, Object?>();
        final windowId = args['windowId'] as String?;
        if (windowId != null) {
          unregisterChildWindow(windowId);
          onChildWindowDetached?.call(windowId);
        }
        return null;
    }
    return null;
  }

  /// Client handler: applies data pushed from the host.
  Future<dynamic> _onClientCall(MethodCall call) async {
    if (call.method == 'onData') {
      final args = (call.arguments as Map).cast<String, Object?>();
      final deviceId = args['deviceId'] as int;
      final name = args['name'] as String;
      final store = args['store'] as bool? ?? true;
      final data = _decodeTransport(args);
      _applyLocal(deviceId, name, data, store);
    }
    return null;
  }

  /// Host only: builds a codec-safe snapshot of the entire data store.
  List<Map<String, Object?>> _buildSnapshot() {
    final out = <Map<String, Object?>>[];
    _dataStore.forEach((key, value) {
      final transport = _encodeTransport(value);
      if (transport == null) return;
      out.add({'deviceId': key.deviceId, 'name': key.name, ...transport});
    });
    return out;
  }

  /// Stored values keep every mirror current, even before a widget subscribes.
  /// Transient events go only to matching windows. Encode once, and only if
  /// there is a recipient.
  void _forwardToChildren(
    int deviceId,
    String name,
    Object? data,
    bool store, {
    String? exclude,
  }) {
    if (_childChannels.isEmpty) return;
    Map<String, Object?>? args;
    _childChannels.forEach((windowId, channel) {
      if (windowId == exclude) return;
      if (!store) {
        final interests = _childSubscriptions[windowId];
        if (interests == null ||
            !_matchingKeys(deviceId, name).any(interests.contains)) {
          return;
        }
      }
      if (args == null) {
        final transport = _encodeTransport(data);
        if (transport == null) return;
        args = {
          'deviceId': deviceId,
          'name': name,
          ...transport,
          'store': store,
        };
      }
      channel.invokeMethod('onData', args).catchError((Object e) {
        debugPrint('DataBroker: failed to forward data to $windowId: $e');
        return null;
      });
    });
  }

  /// Client only: forwards a locally originated dispatch to the host.
  void _sendToHost(int deviceId, String name, Object? data, bool store) {
    final channel = _clientToHost;
    if (channel == null) return;
    final transport = _encodeTransport(data);
    if (transport == null) return;
    channel
        .invokeMethod('dispatch', {
          'deviceId': deviceId,
          'name': name,
          ...transport,
          'store': store,
          'from': _selfWindowId,
        })
        .catchError((Object e) {
          debugPrint('DataBroker: failed to forward dispatch to host: $e');
          return null;
        });
  }
}

/// Internal structure for storing data keys.
class _DataKey {
  final int deviceId;
  final String name;

  const _DataKey(this.deviceId, this.name);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _DataKey &&
        other.deviceId == deviceId &&
        other.name == name;
  }

  @override
  int get hashCode => deviceId.hashCode ^ name.hashCode;
}

/// Internal subscription information.
class _Subscription {
  final DataBrokerClient client;
  final int deviceId;
  final String name;
  final DataCallback callback;
  final int order;

  const _Subscription({
    required this.client,
    required this.deviceId,
    required this.name,
    required this.callback,
    required this.order,
  });
}
