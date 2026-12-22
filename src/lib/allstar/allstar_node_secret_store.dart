/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License").
See http://www.apache.org/licenses/LICENSE-2.0
*/

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../services/secret_store.dart';
import 'allstar_node.dart';

/// Keeps per-node IAX credentials in the OS secure store, not in broker state,
/// preferences backups, detached-window snapshots, or UI-facing node lists.
class AllStarNodeSecretStore {
  // A secure tombstone makes deletion authoritative if legacy secure-store
  // keys or an old embedded-secret backup reappear later.
  static const String _deletedTombstone =
      '__HTCOMMANDER_ALLSTAR_SECRET_DELETED_93A7C4E1__';

  AllStarNodeSecretStore({
    Future<SecretStoreReadResult> Function(String name)? read,
    Future<bool> Function(String name, String? value)? write,
  }) : _read = read ?? SecretStore.instance.readWithStatus,
       _write = write ?? SecretStore.instance.write;

  final Future<SecretStoreReadResult> Function(String name) _read;
  final Future<bool> Function(String name, String? value) _write;

  /// Stable identity excludes the editable display name and includes every
  /// connection/authentication field that distinguishes node credentials.
  static String _storageIdentity(AllStarNode node) => jsonEncode(<Object?>[
    node.host,
    node.port,
    node.iaxUser,
    node.nodeNumber,
    node.authMode.name,
  ]);

  /// V3 uses a digest rather than reversible Base64URL. Secure-store key names
  /// may be visible in platform metadata, so they should not expose node hosts,
  /// usernames or private node numbers.
  static String _storageName(AllStarNode node) {
    final digest = sha256.convert(utf8.encode(_storageIdentity(node)));
    return 'AllStarNodeIaxSecretV3_$digest';
  }

  /// V2 key retained as a migration source for builds using the previous
  /// reversible identity encoding.
  static String _v2StorageName(AllStarNode node) {
    final encoded = base64Url.encode(utf8.encode(_storageIdentity(node)));
    return 'AllStarNodeIaxSecretV2_$encoded';
  }

  /// Key used by the first secure-store implementation.
  static String _legacyStorageName(AllStarNode node) {
    final encoded = base64Url.encode(utf8.encode(node.key));
    return 'AllStarNodeIaxSecret_$encoded';
  }

  Future<bool> _removeLegacyCredentials(AllStarNode node) async {
    var removed = true;
    for (final legacyName in [
      _v2StorageName(node),
      _legacyStorageName(node),
    ]) {
      final SecretStoreReadResult legacy = await _read(legacyName);
      if (!legacy.succeeded) {
        removed = false;
        continue;
      }
      if (legacy.value != null &&
          legacy.value!.isNotEmpty &&
          !await _write(legacyName, null)) {
        // The V3 value or tombstone remains authoritative, but report that an
        // obsolete encrypted key could not be retired.
        removed = false;
      }
    }
    return removed;
  }

  /// Migrates an embedded legacy secret and returns a hydrated in-memory node.
  /// Null means a required secure read/write failed; callers must retain the
  /// legacy record and must not claim that migration succeeded.
  Future<AllStarNode?> migrateAndHydrate(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) {
      return node.copyWith(iaxSecret: '');
    }
    final String name = _storageName(node);
    final SecretStoreReadResult result = await _read(name);
    if (!result.succeeded) return null;
    if (result.value == _deletedTombstone) {
      // Explicit deletion wins over older node maps and V1/V2 secure entries.
      await _removeLegacyCredentials(node);
      return node.copyWith(iaxSecret: '');
    }
    if (node.iaxSecret.isNotEmpty) {
      if (!await _write(name, node.iaxSecret)) return null;
      await _removeLegacyCredentials(node);
      return node;
    }

    if (result.value != null && result.value!.isNotEmpty) {
      await _removeLegacyCredentials(node);
      return node.copyWith(iaxSecret: result.value!);
    }

    // Migrate the previous V2 key before consulting the original V1 key.
    final String v2Name = _v2StorageName(node);
    final SecretStoreReadResult v2 = await _read(v2Name);
    if (!v2.succeeded) return null;
    final String v2Secret = v2.value ?? '';
    if (v2Secret.isNotEmpty) {
      if (!await _write(name, v2Secret)) return null;
      await _removeLegacyCredentials(node);
      return node.copyWith(iaxSecret: v2Secret);
    }

    final String legacyName = _legacyStorageName(node);
    final SecretStoreReadResult legacy = await _read(legacyName);
    if (!legacy.succeeded) return null;
    final String legacySecret = legacy.value ?? '';
    if (legacySecret.isEmpty) return node.copyWith(iaxSecret: '');
    if (!await _write(name, legacySecret)) return null;
    await _removeLegacyCredentials(node);
    return node.copyWith(iaxSecret: legacySecret);
  }

  /// Saves an edited credential, including an intentional empty value.
  Future<bool> save(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) return true;
    final String value =
        node.iaxSecret.isEmpty ? _deletedTombstone : node.iaxSecret;
    if (!await _write(_storageName(node), value)) return false;
    await _removeLegacyCredentials(node);
    return true;
  }

  /// Deletes the credential for a node that the user removed or replaced.
  /// The tombstone remains at the V3 key so stale V1/V2 or backup data cannot
  /// silently restore a credential the user explicitly removed.
  Future<bool> remove(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) return true;
    if (!await _write(_storageName(node), _deletedTombstone)) return false;
    return _removeLegacyCredentials(node);
  }
}
