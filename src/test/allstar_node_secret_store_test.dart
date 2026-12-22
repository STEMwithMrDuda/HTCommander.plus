import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/allstar/allstar_node.dart';

void main() {
  test('published node map omits IAX secret by default when requested', () {
    const node = AllStarNode(
      name: 'Test repeater',
      host: 'radio.example.net',
      iaxUser: 'client',
      iaxSecret: 'do-not-publish',
      nodeNumber: '12345',
    );

    final Map<String, Object?> safe = node.toMap(includeSecret: false);
    expect(safe.containsKey('Secret'), isFalse);
    expect(AllStarNode.fromMap(safe).iaxSecret, isEmpty);
  });

  test('legacy node maps remain readable for migration', () {
    final node = AllStarNode.fromMap(<String, Object?>{
      'Name': 'Legacy',
      'Host': 'legacy.example.net',
      'User': 'client',
      'Secret': 'legacy-secret',
      'NodeNumber': '54321',
    });
    expect(node.iaxSecret, 'legacy-secret');
    expect(node.toMap(includeSecret: true)['Secret'], 'legacy-secret');
  });
}
