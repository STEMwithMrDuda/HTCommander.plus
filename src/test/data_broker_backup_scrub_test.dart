import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/services/data_broker.dart';

const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory supportDirectory;

  setUp(() async {
    supportDirectory = await Directory.systemTemp.createTemp(
      'htcommander-backup-test-',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (call) async {
          if (call.method == 'getApplicationSupportDirectory') {
            return supportDirectory.path;
          }
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, null);
    await supportDirectory.delete(recursive: true);
  });

  test('recovers a valid rollback and scrubs legacy AllStar secrets', () async {
    final backup = File(
      '${supportDirectory.path}/shared_preferences.backup.json',
    );
    final rollback = File('${backup.path}.previous');
    const nodeMap = <String, Object?>{
      'Name': 'Test repeater',
      'Host': 'radio.example.net',
      'NodeNumber': '12345',
      'Secret': 'plaintext-iax-secret',
    };
    final encodedNodes =
        '~~JSON:List<Map<String, dynamic>>:${jsonEncode([nodeMap])}';

    await backup.writeAsString('[]');
    await rollback.writeAsString(
      jsonEncode({'databroker_AllStarNodes': encodedNodes}),
    );

    await DataBroker.scrubAllStarNodeSecretsFromBackup({'AllStarNodes'});

    final restored = jsonDecode(await backup.readAsString()) as Map;
    final rawNodes = restored['databroker_AllStarNodes'] as String;
    final separator = rawNodes.indexOf(':', 7);
    final nodes = jsonDecode(rawNodes.substring(separator + 1)) as List;
    final node = nodes.single as Map;

    expect(node.containsKey('Secret'), isFalse);
    expect(node['Name'], 'Test repeater');
    expect(await rollback.exists(), isFalse);
  });

  test('retains both copies when neither backup has a map root', () async {
    final backup = File(
      '${supportDirectory.path}/shared_preferences.backup.json',
    );
    final rollback = File('${backup.path}.previous');
    await backup.writeAsString('[]');
    await rollback.writeAsString('null');

    await DataBroker.scrubAllStarNodeSecretsFromBackup({'AllStarNodes'});

    expect(await backup.readAsString(), '[]');
    expect(await rollback.readAsString(), 'null');
  });
}
