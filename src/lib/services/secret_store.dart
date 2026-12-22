/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License").
See http://www.apache.org/licenses/LICENSE-2.0
*/

import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Result of a secure-store read. A failed read is distinct from a missing key,
/// so callers never mistake a locked/unavailable keychain for an empty secret.
class SecretStoreReadResult {
  const SecretStoreReadResult({required this.succeeded, this.value});

  final bool succeeded;
  final String? value;
}

/// Thin wrapper over the OS-native secret store, mirroring the C#
/// `ISecretStore` seam. Secrets are encrypted at rest by the platform:
/// Keychain (iOS/macOS), Keystore-backed EncryptedSharedPreferences (Android),
/// DPAPI (Windows) and libsecret/Secret Service (Linux).
///
/// The web build has no OS keychain, so [isSupported] is false.
/// Standalone web sessions keep credentials in memory only; hosted web clients
/// proxy device-0 credential writes to the desktop host instead of storing
/// them in browser preferences.
class SecretStore {
  SecretStore._();
  static final SecretStore instance = SecretStore._();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  /// Namespaced so our keys don't collide with anything else in the store.
  static String _key(String name) => 'htc_secret_$name';

  /// Whether an OS-native secret store is available on this platform.
  static bool get isSupported => !kIsWeb;

  /// Reads a secret and reports whether the underlying read succeeded.
  /// A successful read with a null value means the key is absent.
  Future<SecretStoreReadResult> readWithStatus(String name) async {
    if (!isSupported) {
      return const SecretStoreReadResult(succeeded: false);
    }
    try {
      return SecretStoreReadResult(
        succeeded: true,
        value: await _storage.read(key: _key(name)),
      );
    } catch (e) {
      debugPrint('SecretStore.read($name) failed: $e');
      return const SecretStoreReadResult(succeeded: false);
    }
  }

  /// Reads a secret, or null when absent/unsupported/unreadable.
  /// Use [readWithStatus] when absence must be distinguished from failure.
  Future<String?> read(String name) async =>
      (await readWithStatus(name)).value;

  /// Writes a secret. A null or empty value deletes the entry.
  Future<bool> write(String name, String? value) async {
    if (!isSupported) return false;
    try {
      if (value == null || value.isEmpty) {
        await _storage.delete(key: _key(name));
      } else {
        await _storage.write(key: _key(name), value: value);
      }
      return true;
    } catch (e) {
      debugPrint('SecretStore.write($name) failed: $e');
      return false;
    }
  }
}
