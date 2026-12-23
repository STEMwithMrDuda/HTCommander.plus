import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/widgets/compact_tab_bar.dart';

void main() {
  Future<void> pumpBar(
    WidgetTester tester, {
    double width = 360,
    bool showNames = true,
    double sizeScale = 0.75,
    int selectedIndex = 0,
    VoidCallback? onSettings,
    ValueChanged<int>? onSelected,
    void Function(int, Offset)? onContextMenu,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = Size(width, 700);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: CompactTabBar(
                destinations: [
                  for (var i = 0; i < 12; i++)
                    NavigationDestination(
                      icon: const Icon(Icons.radio, size: 32),
                      label: 'Tab $i',
                    ),
                ],
                selectedIndex: selectedIndex,
                onSelected: onSelected ?? (_) {},
                onContextMenu: onContextMenu ?? (_, _) {},
                showNames: showNames,
                moreLabel: 'More',
                keyboardVisible: MediaQuery.viewInsetsOf(context).bottom > 0,
                sizeScale: sizeScale,
                onSettings: onSettings ?? () {},
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('Settings shortcut stays fixed at the right edge', (tester) async {
    var opened = false;
    await pumpBar(tester, onSettings: () => opened = true);
    final settingsButton = find.byTooltip('Settings');
    expect(settingsButton, findsOneWidget);
    expect(tester.getRect(settingsButton).right, lessThanOrEqualTo(360));
    expect(tester.getRect(settingsButton).right, greaterThan(350));
    await tester.tap(settingsButton);
    expect(opened, isTrue);
  });

  testWidgets('tab bar size follows the configured scale', (tester) async {
    await pumpBar(tester, sizeScale: 0.75);
    final compactHeight = tester.getSize(find.byType(CompactTabBar)).height;
    await pumpBar(tester, sizeScale: 1.0);
    final fullHeight = tester.getSize(find.byType(CompactTabBar)).height;
    expect(fullHeight, greaterThan(compactHeight));
  });

  testWidgets('all tabs are available by horizontal scrolling', (tester) async {
    int? selected;
    await pumpBar(tester, onSelected: (index) => selected = index);
    expect(find.text('Tab 0'), findsOneWidget);
    expect(find.text('Tab 11'), findsNothing);
    expect(find.byType(PopupMenuButton<int>), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(-650, 0));
    await tester.pumpAndSettle();
    expect(find.text('Tab 11'), findsOneWidget);
    await tester.tap(find.text('Tab 11'));
    expect(selected, 11);
  });

  testWidgets('selecting an off-screen tab scrolls it into view', (tester) async {
    await pumpBar(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: CompactTabBar(
              destinations: [
                for (var i = 0; i < 12; i++)
                  NavigationDestination(
                    icon: const Icon(Icons.radio, size: 32),
                    label: 'Tab $i',
                  ),
              ],
              selectedIndex: 10,
              onSelected: (_) {},
              onContextMenu: (_, _) {},
              showNames: true,
              moreLabel: 'More',
              keyboardVisible: false,
              sizeScale: 0.75,
              onSettings: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tab 10'), findsOneWidget);
    expect(tester.getRect(find.text('Tab 10')).right, lessThanOrEqualTo(360));
  });

  testWidgets('icon-only tabs also scroll and remain compact', (tester) async {
    await pumpBar(tester, width: 336, showNames: false);
    expect(find.text('Tab 0'), findsNothing);
    expect(find.byType(PopupMenuButton<int>), findsNothing);
    expect(find.byIcon(Icons.radio), findsWidgets);
    await tester.drag(find.byType(ListView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard hides bottom tabs and closing it restores them', (
    tester,
  ) async {
    await pumpBar(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pump();
    expect(find.byIcon(Icons.radio), findsNothing);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    expect(find.byIcon(Icons.radio), findsWidgets);
  });

  testWidgets('bottom navigation respects the system bottom inset', (
    tester,
  ) async {
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    tester.view.padding = const FakeViewPadding(bottom: 24);
    await pumpBar(tester);
    expect(tester.getRect(find.byType(ListView)).bottom, 676);
  });

  testWidgets('long press retains tab context actions', (tester) async {
    int? contextIndex;
    await pumpBar(tester, onContextMenu: (index, _) => contextIndex = index);
    await tester.longPress(find.text('Tab 2'));
    expect(contextIndex, 2);
  });
}
