import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/ui/fab/qora_fab.dart';
import 'package:qora_devtools_overlay/src/ui/panel/inspector/query/query_inspector.dart';
import 'package:qora_devtools_overlay/src/ui/panel/list/queries/queries_tab.dart';
import 'package:qora_devtools_overlay/src/ui/panel/secondary/timeline_tab.dart';

class _Todo {
  const _Todo();
  Map<String, Object?> toJson() => {'title': 'Buy milk'};
}

void main() {
  late QoraClient client;

  setUp(() => client = QoraClient());
  tearDown(() => client.dispose());

  Future<void> fetch(WidgetTester tester, String key) => tester.runAsync(
        () => client.fetchQuery<int>(
          key: [key],
          fetcher: () async => 1,
          options: const QoraOptions(staleTime: Duration(seconds: 30)),
        ),
      );

  /// Mounts the overlay closed, so its timeline records what follows.
  Future<void> mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      child: const SizedBox.expand(),
    ));
  }

  Future<void> openOn(WidgetTester tester, String label) async {
    await tester.tap(find.byType(QoraFab));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(QueriesTab),
      matching: find.text(label),
    ));
    await tester.pumpAndSettle();
  }

  Finder inInspector(Finder matching) =>
      find.descendant(of: find.byType(QueryInspector), matching: matching);

  testWidgets('Options shows overridden values and greys defaults',
      (tester) async {
    await mount(tester);
    await fetch(tester, 'todos');
    await openOn(tester, 'todos');

    await tester.tap(inInspector(find.text('Options')));
    await tester.pumpAndSettle();
    expect(inInspector(find.text('30s')), findsOneWidget);
    expect(inInspector(find.text('3 (default)')), findsOneWidget);
  });

  testWidgets('History lists the events of the selected query only',
      (tester) async {
    await mount(tester);
    await fetch(tester, 'alpha');
    await fetch(tester, 'beta');
    await openOn(tester, 'alpha');

    await tester.tap(inInspector(find.text('History')));
    await tester.pumpAndSettle();
    expect(inInspector(find.byType(TimelineEventRow)), findsWidgets);
    expect(inInspector(find.textContaining('beta')), findsNothing);
  });

  testWidgets('a removed query says so instead of an empty pane',
      (tester) async {
    client.setQueryData<int>(['todos'], 1);
    await mount(tester);
    await openOn(tester, 'todos');

    client.removeQuery(['todos']);
    await tester.pumpAndSettle();
    expect(find.text('This query was removed from the cache.'), findsOneWidget);
  });

  Future<void> editLeaf(WidgetTester tester, String line, String text) async {
    await tester
        .tap(inInspector(find.textContaining(line, findRichText: true)));
    await tester.pumpAndSettle();
    await tester.enterText(inInspector(find.byType(TextField)), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  testWidgets('editing a JSON leaf writes the cache', (tester) async {
    client.setQueryData<Map<String, dynamic>>(
      ['todo'],
      jsonDecode('{"title": "Buy milk", "done": false}')
          as Map<String, dynamic>,
    );
    await mount(tester);
    await openOn(tester, 'todo');
    expect(inInspector(find.textContaining('Edits change the cache only')),
        findsOneWidget);

    await editLeaf(tester, 'done: false', 'true');
    expect(client.getQueryData<Map<String, dynamic>>(['todo'])!['done'], true);
    expect(inInspector(find.byType(TextField)), findsNothing);
  });

  testWidgets('a typed model is read only', (tester) async {
    client.setQueryData<_Todo>(['model'], const _Todo());
    await mount(tester);
    await openOn(tester, 'model');

    expect(
        inInspector(find.textContaining('Read only: _Todo')), findsOneWidget);
    await tester.tap(
      inInspector(find.textContaining('Buy milk', findRichText: true)),
    );
    await tester.pumpAndSettle();
    expect(inInspector(find.byType(TextField)), findsNothing);
  });

  testWidgets('a typed collection refuses edits and says why', (tester) async {
    client.setQueryData<Map<String, int>>(['counts'], {'a': 1});
    await mount(tester);
    await openOn(tester, 'counts');

    await editLeaf(tester, 'a: 1', '2');
    expect(client.getQueryData<Map<String, int>>(['counts']), {'a': 1});
    expect(
      inInspector(find.textContaining('Typed collections')),
      findsOneWidget,
    );
  });

  testWidgets('new data closes an open edit field', (tester) async {
    client.setQueryData<Map<String, dynamic>>(['todo'], {'title': 'a'});
    await mount(tester);
    await openOn(tester, 'todo');
    await tester
        .tap(inInspector(find.textContaining('title', findRichText: true)));
    await tester.pumpAndSettle();
    expect(inInspector(find.byType(TextField)), findsOneWidget);

    client.setQueryData<Map<String, dynamic>>(['todo'], {'title': 'b'});
    await tester.pumpAndSettle();
    expect(inInspector(find.byType(TextField)), findsNothing);
  });

  testWidgets('a NaN leaf is not editable', (tester) async {
    client.setQueryData<Map<String, dynamic>>(['m'], {'x': double.nan});
    await mount(tester);
    await openOn(tester, 'm');

    await tester
        .tap(inInspector(find.textContaining('NaN', findRichText: true)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(inInspector(find.byType(TextField)), findsNothing);
  });
}
