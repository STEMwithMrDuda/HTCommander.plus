import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/aprs/aprs_link_policy.dart';
import 'package:htcommander/dialogs/aprs_guided_templates_dialog.dart';

void main() {
  testWidgets('private message template validates and returns a draft', (tester) async {
    AprsGuidedDraft? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async {
            result = await showAprsGuidedTemplateDialog(context);
          },
          child: const Text('Open'),
        ),
      )),
    ));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Use draft')).onPressed, isNull);

    await tester.enterText(find.byType(TextField).at(0), 'K1ABC');
    await tester.enterText(find.byType(TextField).at(1), 'I am safe.');
    await tester.pumpAndSettle();

    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Use draft')).onPressed, isNotNull);
    await tester.tap(find.text('Use draft'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.kind, AprsGuidedTemplateKind.privateMessage);
    expect(result!.destination, 'K1ABC');
    expect(result!.message, 'I am safe.');
    expect(result!.policy, AprsLinkPolicy.automatic);
    expect(result!.includeLocation, isFalse);
  });

  testWidgets('status update uses the station beacon workflow', (tester) async {
    AprsGuidedDraft? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async {
            result = await showAprsGuidedTemplateDialog(context);
          },
          child: const Text('Open'),
        ),
      )),
    ));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<AprsGuidedTemplateKind>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Station status update').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Available for assistance.');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Include my current position'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send status update'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.kind, AprsGuidedTemplateKind.statusUpdate);
    expect(result!.message, 'Available for assistance.');
    expect(result!.includeLocation, isFalse);
  });
  testWidgets('weather report composes a guided outgoing message', (tester) async {
    AprsGuidedDraft? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async {
            result = await showAprsGuidedTemplateDialog(context);
          },
          child: const Text('Open'),
        ),
      )),
    ));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<AprsGuidedTemplateKind>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weather report').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'K1ABC');
    await tester.enterText(find.byType(TextField).at(1), 'Clear skies');
    await tester.enterText(find.byType(TextField).at(2), '18 C');
    await tester.enterText(find.byType(TextField).at(3), 'NW 5 mph');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use draft'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.kind, AprsGuidedTemplateKind.weatherReport);
    expect(result!.destination, 'K1ABC');
    expect(result!.message, 'Weather: Clear skies Temperature: 18 C Wind: NW 5 mph');
  });

}
