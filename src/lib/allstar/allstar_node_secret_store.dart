/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0 (the "License").
See http://www.apache.org/licenses/LICENSE-2.0
*/

import 'dart:convert';

import '../services/secret_store.dart';
import 'allstar_node.dart';

/// Outcome of migrating a persisted AllStar node list.
///
/// A caller may replace the persisted list and scrub its backup only when
/// [succeeded] is true. On any failed secure write or unrecognized record,
/// the caller must keep the complete original list so legacy data stays recoverable.
class AllStarNodeListMigration {
  const AllStarNodeListMigration({
    required this.nodes,
    required this.sanitized,
    required this.changed,
    required this.succeeded,
  });

  final List<AllStarNode> nodes;
  final List<Map<String, Object?>> sanitized;
  final bool changed;
  final bool succeeded;

  bool get shouldPersist => changed && succeeded;
  bool get shouldScrubBackup => succeeded && nodes.isNotEmpty;
}

/// Keeps per-node IAX credentials in the OS secure store, not in broker state,
/// preferences backups, detached-window snapshots, or UI-facing node lists.
///
/// The optional callbacks are a narrow test seam. Production callers use the
/// singleton OS-backed [SecretStore]; tests can inject deterministic storage
/// without invoking platform channels.
class AllStarNodeSecretStore {
  AllStarNodeSecretStore({
    Future<String?> Function(String name)? readSecret,
    Future<bool> Function(String name, String? value)? writeSecret,
  }) : _readSecret = readSecret ?? SecretStore.instance.readStrict,
       _writeSecret = writeSecret ?? SecretStore.instance.write;

  final Future<String?> Function(String name) _readSecret;
  final Future<bool> Function(String name, String? value) _writeSecret;

  static String _storageName(AllStarNode node) {
    // Base64URL gives a deterministic, collision-free key without relying on
    // Dart's process-randomized String.hashCode implementation.
    // The display name is deliberately excluded: renaming a saved node
    // must not orphan its credential. The connection identity is stable across
    // UI label edits while distinguishing separate node/user/port tuples.
    final String identity = base64Url.encode(
      utf8.encode(
        '${node.host.trim().toLowerCase()}|${node.port}|'
        '${node.iaxUser}|${node.nodeNumber.trim()}',
      ),
    );
    return 'AllStarNodeIaxSecret_$identity';
  }

  /// Key used by earlier versions, before display names were removed from the
  /// secure-store identity. Read it once and migrate forward for compatibility.
  static String _legacyStorageName(AllStarNode node) {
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
      if (!await _writeSecret(name, node.iaxSecret)) return null;
      return node;
    }
    String? stored;
    try {
      stored = await _readSecret(name);
    } catch (_) {
      // A read failure is not the same as a missing key. Keep the legacy
      // record and its backup recoverable rather than silently dropping it.
      return null;
    }
    if (stored != null && stored.isNotEmpty) {
      return node.copyWith(iaxSecret: stored);
    }

    // Upgrade credentials written by the previous display-name-based key
    // scheme. Keep the old copy until the new secure write succeeds.
    final String legacyName = _legacyStorageName(node);
    if (legacyName == name) return node.copyWith(iaxSecret: '');
    String? legacySecret;
    try {
      legacySecret = await _readSecret(legacyName);
    } catch (_) {
      return null;
    }
    if (legacySecret == null || legacySecret.isEmpty) {
      return node.copyWith(iaxSecret: '');
    }
    if (!await _writeSecret(name, legacySecret)) return null;
    await _writeSecret(legacyName, null);
    return node.copyWith(iaxSecret: legacySecret);
  }

  /// Migrates a complete persisted node list as one atomic persistence unit.
  ///
  /// Successful secure writes may remain in the OS keychain if a later node
  /// fails, but the caller must not persist a partially sanitized list or scrub
  /// the backup until every node has migrated successfully.
  Future<AllStarNodeListMigration> migrateList(List<dynamic> entries) async {
    final List<AllStarNode> nodes = <AllStarNode>[];
    final List<Map<String, Object?>> sanitized =
        <Map<String, Object?>>[];
    var changed = false;
    var succeeded = true;

    for (final Object? entry in entries) {
      if (entry is! Map) {
        // An unknown record means this is not a complete migration. Keep the
        // original persisted list and backup intact rather than dropping data.
        succeeded = false;
        continue;
      }
      final Map<String, Object?> map = Map<String, Object?>.from(entry);
      final AllStarNode legacyNode = AllStarNode.fromMap(map);
      final AllStarNode? hydrated = await migrateAndHydrate(legacyNode);
      if (hydrated == null) {
        // Keep the original record in the result; the caller must not persist
        // this partial result when succeeded is false.
        nodes.add(legacyNode);
        sanitized.add(map);
        succeeded = false;
      } else {
        nodes.add(hydrated);
        sanitized.add(hydrated.toMap(includeSecret: false));
        if (map.containsKey('Secret') || map.containsKey('secret')) {
          changed = true;
        }
      }
    }

    return AllStarNodeListMigration(
      nodes: nodes,
      sanitized: sanitized,
      changed: changed,
      succeeded: succeeded,
    );
  }

  /// Saves an edited credential, including an intentional empty value.
  Future<bool> save(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) return true;
    return _writeSecret(_storageName(node), node.iaxSecret);
  }

  /// Deletes the credential for a node that the user removed or replaced.
  Future<bool> remove(AllStarNode node) async {
    if (node.authMode == AllStarAuthMode.account) return true;
    final bool currentRemoved = await _writeSecret(_storageName(node), null);
    final bool legacyRemoved = await _writeSecret(
      _legacyStorageName(node),
      null,
    );
    return currentRemoved && legacyRemoved;
  }
}
