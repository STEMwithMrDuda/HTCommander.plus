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
  static String _storageName(AllStarNode node) {
    // Base64URL gives a deterministic, collision-free key without relying on
    // Dart's process-randomized String.hashCode implementation.
    final String identity = base64Url.encode(utf8.encode(node.key));
    return 'AllStarNodeIaxSecret_$identity';
  }

  /// Migrates an embedded legacy secret and returns a hydrated in-memory node.
  /// Null means a required secure write failed; callers must retain the legacy
  /// record and must not claim that migration succeeded.
  Future<AllStarNode?> migrateAndHydrate(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) {
      return node.copyWith(iaxSecret: '');
    }
    final String name = _storageName(node);
    if (node.iaxSecret.isNotEmpty) {
      if (!await SecretStore.instance.write(name, node.iaxSecret)) return null;
      return node;
    }
    final String? stored = await SecretStore.instance.read(name);
    return node.copyWith(iaxSecret: stored ?? '');
  }

  /// Saves an edited credential, including an intentional empty value.
  Future<bool> save(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) return true;
    return SecretStore.instance.write(
      _storageName(node),
      node.iaxSecret,
    );
  }

  /// Deletes the credential for a node that the user removed or replaced.
  Future<bool> remove(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) return true;
    return SecretStore.instance.write(_storageName(node), null);
  }
}
