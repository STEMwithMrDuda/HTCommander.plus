/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License").
See http://www.apache.org/licenses/LICENSE-2.0
*/

import 'dart:convert';

import '../services/secret_store.dart';
import 'allstar_node.dart';

/// Keeps per-node IAX credentials in the OS secure store, not in broker state,
/// preferences backups, detached-window snapshots, or UI-facing node lists.
class AllStarNodeSecretStore {
  AllStarNodeSecretStore({
    Future<SecretStoreReadResult> Function(String name)? read,
    Future<bool> Function(String name, String? value)? write,
  }) : _read = read ?? SecretStore.instance.readWithStatus,
       _write = write ?? SecretStore.instance.write;

  final Future<SecretStoreReadResult> Function(String name) _read;
  final Future<bool> Function(String name, String? value) _write;

  /// V2 identity excludes the editable display name and includes every
  /// connection/authentication field that distinguishes node credentials.
  /// JSON encoding avoids delimiter ambiguities; Base64URL avoids key collisions
  /// from Dart's process-randomized String.hashCode implementation.
  static String _storageName(AllStarNode node) {
    final String identity = jsonEncode(<Object?>[
      node.host,
      node.port,
      node.iaxUser,
      node.nodeNumber,
      node.authMode.name,
    ]);
    return 'AllStarNodeIaxSecretV2_${base64Url.encode(utf8.encode(identity))}';
  }

  /// Key used by the first secure-store implementation. Read it during
  /// migration so existing installations keep their saved IAX credentials.
  static String _legacyStorageName(AllStarNode node) {
    final String identity = base64Url.encode(utf8.encode(node.key));
    return 'AllStarNodeIaxSecret_$identity';
  }

  Future<void> _removeLegacyCredential(AllStarNode node) async {
    final String legacyName = _legacyStorageName(node);
    final SecretStoreReadResult legacy = await _read(legacyName);
    if (legacy.succeeded && legacy.value != null && legacy.value!.isNotEmpty) {
      // Failure only leaves an unused old key behind; the V2 copy is already
      // durable and remains the authoritative credential.
      await _write(legacyName, null);
    }
  }

  /// Migrates an embedded legacy secret and returns a hydrated in-memory node.
  /// Null means a required secure read/write failed; callers must retain the
  /// legacy record and must not claim that migration succeeded.
  Future<AllStarNode?> migrateAndHydrate(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) {
      return node.copyWith(iaxSecret: '');
    }
    final String name = _storageName(node);
    if (node.iaxSecret.isNotEmpty) {
      if (!await _write(name, node.iaxSecret)) return null;
      await _removeLegacyCredential(node);
      return node;
    }

    final SecretStoreReadResult result = await _read(name);
    if (!result.succeeded) return null;
    if (result.value != null && result.value!.isNotEmpty) {
      // A previous V1-key deletion may have failed after the V2 credential
      // was safely written. Retry cleanup whenever the authoritative V2 value
      // is read so obsolete encrypted copies do not persist indefinitely.
      await _removeLegacyCredential(node);
      return node.copyWith(iaxSecret: result.value!);
    }

    final String legacyName = _legacyStorageName(node);
    final SecretStoreReadResult legacy = await _read(legacyName);
    if (!legacy.succeeded) return null;
    final String legacySecret = legacy.value ?? '';
    if (legacySecret.isEmpty) return node.copyWith(iaxSecret: '');
    if (!await _write(name, legacySecret)) return null;
    await _write(legacyName, null);
    return node.copyWith(iaxSecret: legacySecret);
  }

  /// Saves an edited credential, including an intentional empty value.
  Future<bool> save(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) return true;
    if (!await _write(_storageName(node), node.iaxSecret)) return false;
    await _removeLegacyCredential(node);
    return true;
  }

  /// Deletes the credential for a node that the user removed or replaced.
  Future<bool> remove(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) return true;
    final bool currentRemoved = await _write(_storageName(node), null);
    final bool legacyRemoved = await _write(_legacyStorageName(node), null);
    return currentRemoved && legacyRemoved;
  }
}
