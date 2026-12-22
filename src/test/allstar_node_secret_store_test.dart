import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/allstar/allstar_node.dart';
import 'package:htcommander/allstar/allstar_node_secret_store.dart';

AllStarNode _node({
  String name = 'Test repeater',
  String secret = '',
  AllStarAuthMode authMode = AllStarAuthMode.node,
}) => AllStarNode(
  name: name,
  host: 'radio.example.net',
  iaxUser: 'client',
  iaxSecret: secret,
  nodeNumber: '12345',
  authMode: authMode,
);

void main() {
  test('published node map omits IAX secret by default when requested', () {
    final AllStarNode node = _node(secret: 'do-not-publish');
    final Map<String, Object?> safe = node.toMap(includeSecret: false);
    expect(safe.containsKey('Secret'), isFalse);
    expect(AllStarNode.fromMap(safe).iaxSecret, isEmpty);
  });

  test('legacy node maps remain readable for migration', () {
    final AllStarNode node = AllStarNode.fromMap(<String, Object?>{
      'Name': 'Legacy',
      'Host': 'legacy.example.net',
      'User': 'client',
      'Secret': 'legacy-secret',
      'NodeNumber': '54321',
    });
    expect(node.iaxSecret, 'legacy-secret');
    expect(node.toMap(includeSecret: true)['Secret'], 'legacy-secret');
  });

  test('migrates an embedded credential into injected secure storage', () async {
    final Map<String, String> secrets = <String, String>{};
    final store = AllStarNodeSecretStore(
      readSecret: (name) async => secrets[name],
      writeSecret: (name, value) async {
        if (value == null || value.isEmpty) {
          secrets.remove(name);
        } else {
          secrets[name] = value;
        }
        return true;
      },
    );

    final AllStarNode? migrated =
        await store.migrateAndHydrate(_node(secret: 'legacy-secret'));

    expect(migrated?.iaxSecret, 'legacy-secret');
    expect(secrets.values, contains('legacy-secret'));
    expect(migrated?.toMap(includeSecret: false).containsKey('Secret'), isFalse);
  });

  test('hydrates a migrated credential after constructing a new store', () async {
    final Map<String, String> secrets = <String, String>{};
    final writer = AllStarNodeSecretStore(
      readSecret: (name) async => secrets[name],
      writeSecret: (name, value) async {
        if (value == null || value.isEmpty) {
          secrets.remove(name);
        } else {
          secrets[name] = value;
        }
        return true;
      },
    );
    await writer.migrateAndHydrate(_node(secret: 'persisted-secret'));

    final reader = AllStarNodeSecretStore(
      readSecret: (name) async => secrets[name],
      writeSecret: (_, _) async => true,
    );
    final AllStarNode? hydrated =
        await reader.migrateAndHydrate(_node());

    expect(hydrated?.iaxSecret, 'persisted-secret');
  });

  test('migrates old display-name keys before a later node rename', () async {
    final AllStarNode original = _node(name: 'Original label');
    final String legacyName =
        'AllStarNodeIaxSecret_${base64Url.encode(utf8.encode(original.key))}';
    final Map<String, String> secrets = <String, String>{
      legacyName: 'legacy-key-secret',
    };
    final store = AllStarNodeSecretStore(
      readSecret: (name) async => secrets[name],
      writeSecret: (name, value) async {
        if (value == null || value.isEmpty) {
          secrets.remove(name);
        } else {
          secrets[name] = value;
        }
        return true;
      },
    );

    final AllStarNode? migrated = await store.migrateAndHydrate(original);
    expect(migrated?.iaxSecret, 'legacy-key-secret');
    expect(secrets.containsKey(legacyName), isFalse);

    final AllStarNode? renamed = await store.migrateAndHydrate(
      original.copyWith(name: 'New label', iaxSecret: ''),
    );
    expect(renamed?.iaxSecret, 'legacy-key-secret');
  });

  test('does not return a migrated node when secure write fails', () async {
    final store = AllStarNodeSecretStore(
      readSecret: (_) async => null,
      writeSecret: (_, _) async => false,
    );

    final AllStarNode legacy = _node(secret: 'recoverable-legacy-secret');
    final AllStarNode? migrated = await store.migrateAndHydrate(legacy);

    expect(migrated, isNull);
    expect(legacy.iaxSecret, 'recoverable-legacy-secret');
  });

  test('secure-store read errors prevent migration and backup scrubbing', () async {
    final store = AllStarNodeSecretStore(
      readSecret: (_) async => throw StateError('keychain unavailable'),
      writeSecret: (_, _) async => true,
    );

    final AllStarNodeListMigration result = await store.migrateList([
      <String, Object?>{
        'Name': 'Saved node',
        'Host': 'radio.example.net',
        'User': 'client',
        'NodeNumber': '12345',
      },
    ]);

    expect(result.succeeded, isFalse);
    expect(result.shouldPersist, isFalse);
    expect(result.shouldScrubBackup, isFalse);
  });

  test('account-auth nodes never read or write per-node IAX secrets', () async {
    var storageCalls = 0;
    final store = AllStarNodeSecretStore(
      readSecret: (_) async {
        storageCalls++;
        return 'unexpected';
      },
      writeSecret: (_, _) async {
        storageCalls++;
        return false;
      },
    );

    final AllStarNode? migrated = await store.migrateAndHydrate(
      _node(secret: 'legacy-secret', authMode: AllStarAuthMode.account),
    );

    expect(migrated?.iaxSecret, isEmpty);
    expect(storageCalls, 0);
  });

  test('save and remove use the stable per-node secure-store entry', () async {
    final Map<String, String> secrets = <String, String>{};
    final store = AllStarNodeSecretStore(
      readSecret: (name) async => secrets[name],
      writeSecret: (name, value) async {
        if (value == null || value.isEmpty) {
          secrets.remove(name);
        } else {
          secrets[name] = value;
        }
        return true;
      },
    );

    final AllStarNode original = _node(secret: 'edited-secret');
    expect(await store.save(original), isTrue);
    expect(secrets.values, contains('edited-secret'));

    final AllStarNode renamed = original.copyWith(name: 'Renamed repeater');
    final AllStarNode? hydrated = await store.migrateAndHydrate(
      renamed.copyWith(iaxSecret: ''),
    );
    expect(hydrated?.iaxSecret, 'edited-secret');
    expect(await store.remove(renamed), isTrue);
    expect(secrets, isEmpty);
  });
  test('a partial list migration never authorizes persistence or backup scrub', () async {
    final List<Map<String, Object?>> legacy = <Map<String, Object?>>[
      <String, Object?>{
        'Name': 'First',
        'Host': 'first.example.net',
        'User': 'client',
        'Secret': 'first-secret',
        'NodeNumber': '11111',
      },
      <String, Object?>{
        'Name': 'Second',
        'Host': 'second.example.net',
        'User': 'client',
        'Secret': 'second-secret',
        'NodeNumber': '22222',
      },
    ];
    final store = AllStarNodeSecretStore(
      readSecret: (_) async => null,
      writeSecret: (_, value) async => value != 'second-secret',
    );

    final AllStarNodeListMigration result = await store.migrateList(legacy);

    expect(result.succeeded, isFalse);
    expect(result.shouldPersist, isFalse);
    expect(result.shouldScrubBackup, isFalse);
    expect(result.nodes.map((node) => node.iaxSecret), [
      'first-secret',
      'second-secret',
    ]);
    expect(result.sanitized[0].containsKey('Secret'), isFalse);
    expect(result.sanitized[1]['Secret'], 'second-secret');
    expect(legacy[0]['Secret'], 'first-secret');
    expect(legacy[1]['Secret'], 'second-secret');
  });

  test('a complete list migration sanitizes all records before persistence', () async {
    final List<Map<String, Object?>> legacy = <Map<String, Object?>>[
      <String, Object?>{
        'Name': 'First',
        'Host': 'first.example.net',
        'User': 'client',
        'Secret': 'first-secret',
        'NodeNumber': '11111',
      },
      <String, Object?>{
        'Name': 'Second',
        'Host': 'second.example.net',
        'User': 'client',
        'Secret': 'second-secret',
        'NodeNumber': '22222',
      },
    ];
    final Map<String, String> secrets = <String, String>{};
    final store = AllStarNodeSecretStore(
      readSecret: (name) async => secrets[name],
      writeSecret: (name, value) async {
        if (value == null || value.isEmpty) {
          secrets.remove(name);
        } else {
          secrets[name] = value;
        }
        return true;
      },
    );

    final AllStarNodeListMigration result = await store.migrateList(legacy);

    expect(result.succeeded, isTrue);
    expect(result.shouldPersist, isTrue);
    expect(result.shouldScrubBackup, isTrue);
    expect(result.nodes.map((node) => node.iaxSecret), [
      'first-secret',
      'second-secret',
    ]);
    expect(result.sanitized, hasLength(2));
    expect(result.sanitized.every((entry) => !entry.containsKey('Secret')), isTrue);
    expect(secrets.values, containsAll(['first-secret', 'second-secret']));
  });

  test('malformed list entries prevent persistence and backup scrubbing', () async {
    final store = AllStarNodeSecretStore(
      readSecret: (_) async => null,
      writeSecret: (_, _) async => true,
    );

    final AllStarNodeListMigration result = await store.migrateList([
      <String, Object?>{
        'Name': 'Valid node',
        'Host': 'radio.example.net',
        'User': 'client',
        'Secret': 'valid-secret',
        'NodeNumber': '12345',
      },
      'unrecognized legacy record',
    ]);

    expect(result.succeeded, isFalse);
    expect(result.shouldPersist, isFalse);
    expect(result.shouldScrubBackup, isFalse);
    expect(result.nodes, hasLength(1));
    expect(result.sanitized.single.containsKey('Secret'), isFalse);
  });

  test('an empty current list does not authorize scrubbing a backup', () async {
    final store = AllStarNodeSecretStore(
      readSecret: (_) async => null,
      writeSecret: (_, _) async => true,
    );

    final AllStarNodeListMigration result = await store.migrateList([]);

    expect(result.succeeded, isTrue);
    expect(result.shouldPersist, isFalse);
    expect(result.shouldScrubBackup, isFalse);
  });

}
