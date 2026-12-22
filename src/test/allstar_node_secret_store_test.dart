import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/allstar/allstar_node.dart';
import 'package:htcommander/allstar/allstar_node_secret_store.dart';
import 'package:htcommander/services/secret_store.dart';

AllStarNode node({String secret = 'test-secret', AllStarAuthMode mode = AllStarAuthMode.node}) =>
    AllStarNode(
      name: 'Test repeater',
      host: 'radio.example.net',
      port: 4569,
      iaxUser: 'client',
      iaxSecret: secret,
      nodeNumber: '12345',
      authMode: mode,
    );

void main() {
  test('node serialization omits IAX secret by default', () {
    final saved = node();
    final Map<String, Object?> safe = saved.toMap();
    expect(safe.containsKey('Secret'), isFalse);
    expect(AllStarNode.fromMap(safe).iaxSecret, isEmpty);
  });

  test('legacy node maps remain readable for migration', () {
    final parsed = AllStarNode.fromMap(<String, Object?>{
      'Name': 'Legacy',
      'Host': 'legacy.example.net',
      'User': 'client',
      'Secret': 'legacy-secret',
      'NodeNumber': '54321',
    });
    expect(parsed.iaxSecret, 'legacy-secret');
  });

  test('migrates legacy credentials into secure storage', () async {
    final values = <String, String>{};
    final store = AllStarNodeSecretStore(
      read: (key) async => SecretStoreReadResult(
        succeeded: true,
        value: values[key],
      ),
      write: (key, value) async {
        if (value == null || value.isEmpty) {
          values.remove(key);
        } else {
          values[key] = value;
        }
        return true;
      },
    );

    final hydrated = await store.migrateAndHydrate(node());
    expect(hydrated?.iaxSecret, 'test-secret');
    expect(values.values, contains('test-secret'));
  });

  test('hydrates a credential when the persisted node map is sanitized', () async {
    final values = <String, String>{};
    final store = AllStarNodeSecretStore(
      read: (key) async => SecretStoreReadResult(
        succeeded: true,
        value: values[key],
      ),
      write: (key, value) async {
        if (value == null || value.isEmpty) {
          values.remove(key);
        } else {
          values[key] = value;
        }
        return true;
      },
    );
    await store.save(node());
    final sanitized = AllStarNode.fromMap(node().toMap());

    final hydrated = await store.migrateAndHydrate(sanitized);
    expect(hydrated?.iaxSecret, 'test-secret');
  });

  test('failed secure migration leaves legacy data available to caller', () async {
    final legacy = node();
    final store = AllStarNodeSecretStore(
      read: (_) async => const SecretStoreReadResult(succeeded: true),
      write: (_, _) async => false,
    );

    final hydrated = await store.migrateAndHydrate(legacy);
    expect(hydrated, isNull);
    expect(legacy.iaxSecret, 'test-secret');
  });

  test('fails closed when secure storage cannot be read', () async {
    final store = AllStarNodeSecretStore(
      read: (_) async => const SecretStoreReadResult(succeeded: false),
      write: (_, _) async => true,
    );

    final hydrated = await store.migrateAndHydrate(
      AllStarNode.fromMap(node(secret: '').toMap()),
    );
    expect(hydrated, isNull);
  });

  test('deletion tombstone overrides embedded and legacy credentials', () async {
    final values = <String, String>{};
    final store = AllStarNodeSecretStore(
      read: (key) async => SecretStoreReadResult(
        succeeded: true,
        value: values[key],
      ),
      write: (key, value) async {
        if (value == null || value.isEmpty) {
          values.remove(key);
        } else {
          values[key] = value;
        }
        return true;
      },
    );

    final saved = node();
    expect(await store.save(saved), isTrue);
    expect(await store.remove(saved), isTrue);

    final restoredFromOldMap = await store.migrateAndHydrate(
      node(secret: 'old-embedded-secret'),
    );
    expect(restoredFromOldMap?.iaxSecret, isEmpty);
    expect(
      values.values,
      contains('__HTCOMMANDER_ALLSTAR_SECRET_DELETED_93A7C4E1__'),
    );
  });

  test('tombstone blocks legacy credentials when cleanup fails', () async {
    final values = <String, String>{};
    final store = AllStarNodeSecretStore(
      read: (key) async => SecretStoreReadResult(
        succeeded: true,
        value: values[key] ??
            (key.startsWith('AllStarNodeIaxSecretV2_') ||
                    key.startsWith('AllStarNodeIaxSecret_')
                ? 'obsolete-secret'
                : null),
      ),
      write: (key, value) async {
        if (key.startsWith('AllStarNodeIaxSecretV3_') &&
            value == '__HTCOMMANDER_ALLSTAR_SECRET_DELETED_93A7C4E1__') {
          values[key] = value!;
          return true;
        }
        if (value == null) return false;
        values[key] = value;
        return true;
      },
    );

    expect(await store.remove(node(secret: '')), isFalse);
    final hydrated = await store.migrateAndHydrate(
      node(secret: 'old-embedded-secret'),
    );

    expect(hydrated?.iaxSecret, isEmpty);
    expect(values.values, contains(
      '__HTCOMMANDER_ALLSTAR_SECRET_DELETED_93A7C4E1__',
    ));
  });

  test('saving an empty node credential writes a tombstone', () async {
    String? stored;
    final store = AllStarNodeSecretStore(
      read: (_) async => const SecretStoreReadResult(succeeded: true),
      write: (_, value) async {
        stored = value;
        return true;
      },
    );

    expect(await store.save(node(secret: '')), isTrue);
    expect(stored, '__HTCOMMANDER_ALLSTAR_SECRET_DELETED_93A7C4E1__');
  });

  test('connection identity ignores display name but includes auth fields', () {
    final original = node();
    expect(
      original.hasSameConnectionIdentity(
        original.copyWith(name: 'Renamed repeater'),
      ),
      isTrue,
    );
    expect(original.hasSameConnectionIdentity(original.copyWith(port: 4570)), isFalse);
    expect(
      original.hasSameConnectionIdentity(
        original.copyWith(iaxUser: 'different-user'),
      ),
      isFalse,
    );
    expect(
      original.hasSameConnectionIdentity(
        original.copyWith(authMode: AllStarAuthMode.account),
      ),
      isFalse,
    );
  });

  test('migrates V2 credentials into a non-identifying V3 key', () async {
    final identity = jsonEncode(<Object?>[
      'radio.example.net',
      4569,
      'client',
      '12345',
      AllStarAuthMode.node.name,
    ]);
    final v2Name =
        'AllStarNodeIaxSecretV2_${base64Url.encode(utf8.encode(identity))}';
    final values = <String, String>{v2Name: 'v2-secret'};
    final store = AllStarNodeSecretStore(
      read: (key) async => SecretStoreReadResult(
        succeeded: true,
        value: values[key],
      ),
      write: (key, value) async {
        if (value == null || value.isEmpty) {
          values.remove(key);
        } else {
          values[key] = value;
        }
        return true;
      },
    );

    final hydrated = await store.migrateAndHydrate(node(secret: ''));

    expect(hydrated?.iaxSecret, 'v2-secret');
    expect(values.keys, hasLength(1));
    expect(values.keys.single, startsWith('AllStarNodeIaxSecretV3_'));
    expect(values.keys.single, isNot(contains('radio.example.net')));
    expect(values.keys.single, hasLength('AllStarNodeIaxSecretV3_'.length + 64));
  });

  test('secure-store key names do not expose node connection identity', () async {
    final writtenKeys = <String>[];
    final store = AllStarNodeSecretStore(
      read: (_) async => const SecretStoreReadResult(succeeded: true),
      write: (key, value) async {
        writtenKeys.add(key);
        return true;
      },
    );

    await store.save(node());

    expect(writtenKeys, hasLength(1));
    expect(writtenKeys.single, startsWith('AllStarNodeIaxSecretV3_'));
    expect(writtenKeys.single, isNot(contains('radio.example.net')));
    expect(writtenKeys.single, isNot(contains('client')));
    expect(writtenKeys.single, hasLength('AllStarNodeIaxSecretV3_'.length + 64));
  });

  test('migrates credentials from the original secure-store key', () async {
    final legacyName = 'AllStarNodeIaxSecret_${base64Url.encode(utf8.encode('Test repeater|radio.example.net|12345'))}';
    final values = <String, String>{legacyName: 'legacy-secure-secret'};
    final store = AllStarNodeSecretStore(
      read: (key) async => SecretStoreReadResult(
        succeeded: true,
        value: values[key],
      ),
      write: (key, value) async {
        if (value == null || value.isEmpty) {
          values.remove(key);
        } else {
          values[key] = value;
        }
        return true;
      },
    );

    final hydrated = await store.migrateAndHydrate(node(secret: ''));
    expect(hydrated?.iaxSecret, 'legacy-secure-secret');
    expect(values.values, contains('legacy-secure-secret'));
    expect(values.containsKey(legacyName), isFalse);
    expect(values.length, 1);
  });

  test('retries legacy secure-key cleanup after V2 credential is present', () async {
    final legacyName =
        'AllStarNodeIaxSecret_${base64Url.encode(utf8.encode('Test repeater|radio.example.net|12345'))}';
    final values = <String, String>{};
    final store = AllStarNodeSecretStore(
      read: (key) async => SecretStoreReadResult(
        succeeded: true,
        value: values[key],
      ),
      write: (key, value) async {
        if (value == null || value.isEmpty) {
          values.remove(key);
        } else {
          values[key] = value;
        }
        return true;
      },
    );

    await store.save(node());
    values[legacyName] = 'obsolete-legacy-secret';
    final sanitized = AllStarNode.fromMap(node(secret: '').toMap());
    final hydrated = await store.migrateAndHydrate(sanitized);

    expect(hydrated?.iaxSecret, 'test-secret');
    expect(values.containsKey(legacyName), isFalse);
    expect(values.length, 1);
  });

  test('display-name changes retain the same secure credential identity', () async {
    final values = <String, String>{};
    final store = AllStarNodeSecretStore(
      read: (key) async => SecretStoreReadResult(
        succeeded: true,
        value: values[key],
      ),
      write: (key, value) async {
        if (value == null || value.isEmpty) {
          values.remove(key);
        } else {
          values[key] = value;
        }
        return true;
      },
    );

    await store.save(node());
    final renamed = await store.migrateAndHydrate(
      node(secret: '').copyWith(name: 'Renamed repeater'),
    );
    expect(renamed?.iaxSecret, 'test-secret');
    expect(values.length, 1);
  });

  test('connection identities that differ by port or username do not collide', () async {
    final values = <String, String>{};
    final store = AllStarNodeSecretStore(
      read: (key) async => SecretStoreReadResult(
        succeeded: true,
        value: values[key],
      ),
      write: (key, value) async {
        if (value == null || value.isEmpty) {
          values.remove(key);
        } else {
          values[key] = value;
        }
        return true;
      },
    );

    await store.save(node());
    final differentPort = await store.migrateAndHydrate(
      node(secret: '').copyWith(port: 4570),
    );
    final differentUser = await store.migrateAndHydrate(
      node(secret: '').copyWith(iaxUser: 'other-client'),
    );
    expect(differentPort?.iaxSecret, isEmpty);
    expect(differentUser?.iaxSecret, isEmpty);
    expect(values.length, 1);
  });

  test('account authentication does not read or write an IAX secret', () async {
    var accesses = 0;
    final store = AllStarNodeSecretStore(
      read: (_) async {
        accesses++;
        return const SecretStoreReadResult(succeeded: true);
      },
      write: (_, _) async {
        accesses++;
        return false;
      },
    );

    final accountNode = node(mode: AllStarAuthMode.account);
    final hydrated = await store.migrateAndHydrate(accountNode);
    expect(hydrated?.iaxSecret, isEmpty);
    expect(await store.save(accountNode), isTrue);
    expect(await store.remove(accountNode), isTrue);
    expect(accesses, 0);
  });
}
