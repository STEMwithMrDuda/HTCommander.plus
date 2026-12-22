import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/allstar/allstar_node.dart';
import 'package:htcommander/allstar/allstar_node_secret_store.dart';

AllStarNode _node({
  String secret = '',
  AllStarAuthMode authMode = AllStarAuthMode.node,
}) => AllStarNode(
  name: 'Test repeater',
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

    expect(await store.save(_node(secret: 'edited-secret')), isTrue);
    expect(secrets.values, contains('edited-secret'));
    expect(await store.remove(_node()), isTrue);
    expect(secrets, isEmpty);
  });
}
