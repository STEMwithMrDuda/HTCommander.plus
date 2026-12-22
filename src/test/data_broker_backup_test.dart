import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/services/data_broker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  late Directory supportDirectory;

  setUp(() async {
    supportDirectory = await Directory.systemTemp.createTemp(
      'htcommander-data-broker-backup-',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (call) async {
          if (call.method == 'getApplicationSupportDirectory') {
            return supportDirectory.path;
          }
          throw MissingPluginException(
            'Unexpected path provider call: ${call.method}',
          );
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    if (await supportDirectory.exists()) {
      await supportDirectory.delete(recursive: true);
    }
  });

  File backupFile() => File(
    '${supportDirectory.path}${Platform.pathSeparator}shared_preferences.backup.json',
  );

  test('scrubs AllStar secrets while preserving node metadata and other settings', () async {
    final nodeList = [
      {
        'Name': 'Local node',
        'Host': 'radio.example.net',
        'NodeNumber': '12345',
        'Secret': 'private-iax-secret',
        'secret': 'legacy-lowercase-secret',
      },
      'legacy non-map entry',
    ];
    const unrelated = '~~JSON:String:"keep-this-value"';
    await backupFile().writeAsString(
      jsonEncode({
        'databroker_AllStarNodes':
            '~~JSON:List<Map<String,dynamic>>:${jsonEncode(nodeList)}',
        'databroker_LastAllStarNode':
            '~~JSON:Map<String,dynamic>:${jsonEncode({
              'Name': 'Last node',
              'Host': 'last.example.net',
              'NodeNumber': '54321',
              'Secret': 'last-private-secret',
            })}',
        'databroker_Unrelated': unrelated,
      }),
    );

    await DataBroker.scrubAllStarNodeSecretsFromBackup({
      'AllStarNodes',
      'LastAllStarNode',
    });

    final result = jsonDecode(await backupFile().readAsString()) as Map;
    final encodedNodes = result['databroker_AllStarNodes'] as String;
    final nodes = jsonDecode(
      encodedNodes.substring(encodedNodes.indexOf(':', 7) + 1),
    ) as List;
    expect(nodes, [
      {
        'Name': 'Local node',
        'Host': 'radio.example.net',
        'NodeNumber': '12345',
      },
      'legacy non-map entry',
    ]);
    final encodedLastNode = result['databroker_LastAllStarNode'] as String;
    final lastNode = jsonDecode(
      encodedLastNode.substring(encodedLastNode.indexOf(':', 7) + 1),
    ) as Map;
    expect(lastNode, {
      'Name': 'Last node',
      'Host': 'last.example.net',
      'NodeNumber': '54321',
    });
    expect(result['databroker_Unrelated'], unrelated);
    expect(await backupFile().exists(), isTrue);
  });

  test('scrubs station AuthPassword fields from structured backups', () async {
    await backupFile().writeAsString(
      jsonEncode({
        'databroker_Stations':
            '~~JSON:List<dynamic>:[{"Callsign":"N0CALL","AuthPassword":"private","Name":"Station"}]',
      }),
    );

    await DataBroker.scrubAllStarNodeSecretsFromBackup({'Stations'});

    final result = jsonDecode(await backupFile().readAsString()) as Map;
    final encoded = result['databroker_Stations'] as String;
    final stations = jsonDecode(
      encoded.substring(encoded.indexOf(':', 7) + 1),
    ) as List;
    expect(stations.single, {'Callsign': 'N0CALL', 'Name': 'Station'});
  });

  test('removes stale rollback copies without restoring old plaintext secrets', () async {
    await backupFile().writeAsString(
      jsonEncode({
        'databroker_AllStarNodes':
            '~~JSON:List<Map<String,dynamic>>:[{"Name":"Safe node"}]',
      }),
    );
    final rollback = File('${backupFile().path}.previous');
    await rollback.writeAsString(
      jsonEncode({
        'databroker_AllStarNodes':
            '~~JSON:List<Map<String,dynamic>>:[{"Name":"Old node","Secret":"plaintext"}]',
      }),
    );

    // No node mutation is needed: backup recovery must still retire the stale
    // rollback copy using the current, valid backup contents.
    await DataBroker.scrubAllStarNodeSecretsFromBackup({'AllStarNodes'});

    expect(await rollback.exists(), isFalse);
    final result = jsonDecode(await backupFile().readAsString()) as Map;
    expect(
      result['databroker_AllStarNodes'],
      '~~JSON:List<Map<String,dynamic>>:[{"Name":"Safe node"}]',
    );
  });

  test('retains a malformed backup when it cannot be safely scrubbed', () async {
    const malformed = '{"databroker_AllStarNodes":';
    await backupFile().writeAsString(malformed);

    await DataBroker.scrubAllStarNodeSecretsFromBackup({'AllStarNodes'});

    expect(await backupFile().readAsString(), malformed);
  });
}
