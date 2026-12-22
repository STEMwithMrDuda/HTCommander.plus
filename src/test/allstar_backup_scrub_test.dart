import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/allstar/allstar_node.dart';
import 'package:htcommander/services/data_broker.dart';

String _encoded(String typeName, Object value) =>
    '~~JSON:$typeName:${jsonEncode(value)}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel pathProviderChannel = MethodChannel(
    'plugins.flutter.io/path_provider',
  );
  late Directory supportDirectory;

  setUp(() async {
    supportDirectory = await Directory.systemTemp.createTemp(
      'htcommander-allstar-backup-',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getApplicationSupportDirectory') {
            return supportDirectory.path;
          }
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    await supportDirectory.delete(recursive: true);
  });

  File backupFile() => File(
    '${supportDirectory.path}${Platform.pathSeparator}'
    'shared_preferences.backup.json',
  );

  test('scrubs node-list and last-node secrets but preserves other data', () async {
    final Map<String, Object?> firstNode = <String, Object?>{
      'Name': 'Repeater',
      'Host': 'radio.example.net',
      'User': 'client',
      'Secret': 'list-secret-uppercase',
      'secret': 'list-secret-lowercase',
      'NodeNumber': '12345',
    };
    final Map<String, Object?> lastNode = <String, Object?>{
      'Name': 'Last repeater',
      'Host': 'last.example.net',
      'User': 'client',
      'Secret': 'last-node-secret',
      'NodeNumber': '54321',
    };
    await backupFile().writeAsString(
      jsonEncode(<String, Object?>{
        'databroker_$allStarNodesKey': _encoded(
          'List<Map<String,dynamic>>',
          <Map<String, Object?>>[firstNode],
        ),
        'databroker_$lastAllStarNodeKey': _encoded(
          'Map<String,dynamic>',
          lastNode,
        ),
        'databroker_CallSign': 'N0CALL',
        'unrelated_setting': <String, Object?>{'enabled': true},
      }),
    );

    await DataBroker.scrubAllStarNodeSecretsFromBackup(<String>{
      allStarNodesKey,
      lastAllStarNodeKey,
    });

    final Map<String, dynamic> saved =
        jsonDecode(await backupFile().readAsString()) as Map<String, dynamic>;
    final String rawList = saved['databroker_$allStarNodesKey'] as String;
    final int listSeparator = rawList.indexOf(':', 7);
    final List<dynamic> nodes =
        jsonDecode(rawList.substring(listSeparator + 1)) as List<dynamic>;
    final Map<String, dynamic> savedNode =
        nodes.single as Map<String, dynamic>;

    final String rawLast = saved['databroker_$lastAllStarNodeKey'] as String;
    final int lastSeparator = rawLast.indexOf(':', 7);
    final Map<String, dynamic> savedLast =
        jsonDecode(rawLast.substring(lastSeparator + 1)) as Map<String, dynamic>;

    expect(savedNode['Name'], 'Repeater');
    expect(savedNode.containsKey('Secret'), isFalse);
    expect(savedNode.containsKey('secret'), isFalse);
    expect(savedLast['Name'], 'Last repeater');
    expect(savedLast.containsKey('Secret'), isFalse);
    expect(saved['databroker_CallSign'], 'N0CALL');
    expect((saved['unrelated_setting'] as Map)['enabled'], isTrue);
    final String sanitizedBackup = await backupFile().readAsString();
    expect(sanitizedBackup, isNot(contains('list-secret-uppercase')));
    expect(sanitizedBackup, isNot(contains('list-secret-lowercase')));
    expect(sanitizedBackup, isNot(contains('last-node-secret')));
  });

  test('keeps the original backup when the temporary write fails', () async {
    final String original = jsonEncode(<String, Object?>{
      'databroker_$allStarNodesKey': _encoded(
        'List<Map<String,dynamic>>',
        <Map<String, Object?>>[
          <String, Object?>{
            'Name': 'Repeater',
            'Secret': 'must-remain-recoverable',
          },
        ],
      ),
      'databroker_CallSign': 'N0CALL',
    });
    await backupFile().writeAsString(original);
    await Directory(
      '${supportDirectory.path}${Platform.pathSeparator}'
      'shared_preferences.backup.tmp',
    ).create();

    await DataBroker.scrubAllStarNodeSecretsFromBackup(<String>{
      allStarNodesKey,
    });

    expect(await backupFile().exists(), isTrue);
    expect(await backupFile().readAsString(), original);
  });

  test('leaves malformed backup data untouched', () async {
    await backupFile().writeAsString('not valid JSON');

    await DataBroker.scrubAllStarNodeSecretsFromBackup(<String>{
      allStarNodesKey,
    });

    expect(await backupFile().readAsString(), 'not valid JSON');
  });
  test('concurrent AllStar backup scrubs preserve both sanitized records', () async {
    await backupFile().writeAsString(
      jsonEncode(<String, Object?>{
        'databroker_$allStarNodesKey': _encoded(
          'List<Map<String,dynamic>>',
          <Map<String, Object?>>[
            <String, Object?>{'Name': 'Repeater', 'Secret': 'node-secret'},
          ],
        ),
        'databroker_$lastAllStarNodeKey': _encoded(
          'Map<String,dynamic>',
          <String, Object?>{'Name': 'Last repeater', 'Secret': 'last-secret'},
        ),
        'unrelated_setting': 'preserve-me',
      }),
    );

    await Future.wait([
      DataBroker.scrubAllStarNodeSecretsFromBackup(<String>{allStarNodesKey}),
      DataBroker.scrubAllStarNodeSecretsFromBackup(<String>{lastAllStarNodeKey}),
    ]);

    final String sanitized = await backupFile().readAsString();
    expect(sanitized, isNot(contains('node-secret')));
    expect(sanitized, isNot(contains('last-secret')));
    expect(sanitized, contains('preserve-me'));
  });

}
