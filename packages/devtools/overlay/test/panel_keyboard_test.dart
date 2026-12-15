import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/node_detail.dart';
import 'package:qora_devtools_overlay/src/shell/launcher/qora_fab.dart';
import 'package:qora_devtools_overlay/src/shell/inspector_panel.dart';
import 'package:qora_devtools_overlay/src/shell/qora_panel.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_search_bar.dart';

void main() {
  late QoraClient client;
  late TextEditingController appText;

  setUp(() {
    client = QoraClient();
    appText = TextEditingController();
    client.setQueryData<Map<String, Object?>>(['todo'], {'title': 'milk'});
  });

  tearDown(() {
    client.dispose();
    appText.dispose();
  });

  Future<void> pump(WidgetTester tester, {Size size = const Size(1200, 800)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      child: MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              child: TextField(key: const Key('app'), controller: appText),
            ),
          ),
        ),
      ),
    ));
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byType(QoraFab));
    await tester.pumpAndSettle();
  }

  Finder panel() => find.byKey(QoraPanel.surfaceKey);

  bool searchFocused(WidgetTester tester) {
    final field = find.descendant(
      of: find.byType(QuerySearchBar),
      matching: find.byType(EditableText),
    );
    return tester.widget<EditableText>(field).focusNode.hasFocus;
  }

  Future<void> selectTodo(WidgetTester tester) async {
    await tester.tap(find.text('todo').first);
    await tester.pumpAndSettle();
  }

  testWidgets('Escape closes the panel without a click first', (tester) async {
    await pump(tester);
    await open(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(panel(), findsNothing);
  });

  testWidgets('closing hands focus back to the app', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('app')));
    await tester.pump();
    final app = tester.widget<EditableText>(find.descendant(
      of: find.byKey(const Key('app')),
      matching: find.byType(EditableText),
    ));
    expect(app.focusNode.hasFocus, isTrue);

    await open(tester);
    expect(app.focusNode.hasFocus, isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(app.focusNode.hasFocus, isTrue);
  });

  testWidgets('Escape in the value editor cancels the edit, not the panel',
      (tester) async {
    await pump(tester);
    await open(tester);
    await selectTodo(tester);
    await tester.tap(find.descendant(
      of: find.byType(InspectorPanel),
      matching: find.textContaining('milk', findRichText: true),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit value'));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(panel(), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(NodeDetail),
        matching: find.byType(TextField),
      ),
      findsNothing,
    );
  });

  testWidgets('/ shows the Queries list and focuses its search',
      (tester) async {
    await pump(tester);
    await open(tester);
    // The tab bar scrolls when the labels are wider than the column.
    await tester.ensureVisible(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
    await tester.pumpAndSettle();

    expect(find.byType(QuerySearchBar), findsOneWidget);
    expect(searchFocused(tester), isTrue);
  });

  testWidgets('/ on a phone goes back from the inspector to the list',
      (tester) async {
    await pump(tester, size: const Size(390, 844));
    await open(tester);
    await selectTodo(tester);
    expect(find.byType(QuerySearchBar), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
    await tester.pumpAndSettle();

    expect(searchFocused(tester), isTrue);
  });

  testWidgets('a slash typed in a text field stays text', (tester) async {
    await pump(tester);
    await open(tester);
    await tester.tap(find.byType(QuerySearchBar));
    await tester.pump();

    // Not handled by the panel, so the platform types it into the field.
    expect(
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/'),
      isFalse,
    );
  });

  testWidgets('Escape closes an open menu before the panel', (tester) async {
    await pump(tester);
    await open(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Hide inactive queries'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('Hide inactive queries'), findsNothing);
    expect(panel(), findsOneWidget);
  });

  testWidgets('/ with no query shown leaves no focus request behind',
      (tester) async {
    await pump(tester);
    await open(tester);
    client.removeQuery(['todo']);
    await tester.pumpAndSettle();
    expect(find.byType(QuerySearchBar), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('app')));
    await tester.pump();
    client.setQueryData<int>(['other'], 1);
    await tester.pumpAndSettle();

    expect(searchFocused(tester), isFalse);
  });
}
