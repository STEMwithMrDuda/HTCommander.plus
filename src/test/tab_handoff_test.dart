import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/services/tab_handoff.dart';

void main() {
  test('selects an available visible tab', () {
    expect(
      tabHandoffDisposition(exists: true, available: true, hidden: false),
      TabHandoffDisposition.select,
    );
  });

  test('reveals an available tab explicitly requested by a handoff', () {
    expect(
      tabHandoffDisposition(exists: true, available: true, hidden: true),
      TabHandoffDisposition.revealAndSelect,
    );
  });

  test('does not unhide a tab unavailable under current capabilities', () {
    expect(
      tabHandoffDisposition(exists: true, available: false, hidden: true),
      TabHandoffDisposition.unavailable,
    );
  });

  test('retains pending behavior while the tab list is rebuilding', () {
    expect(
      tabHandoffDisposition(exists: false, available: false, hidden: false),
      TabHandoffDisposition.unknown,
    );
  });
}
