import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/node_detail.dart';
import 'package:qora_devtools_overlay/src/shell/launcher/qora_fab.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_inspector.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_tab.dart';
import 'package:qora_devtools_overlay/src/features/timeline/timeline_tab.dart';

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
  Future<void> mount(WidgetTester tester, {double height = 800}) async {
    tester.view.physicalSize = Size(1200, height);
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

  testWidgets('the summary is aligned left in a wide inspector',
      (tester) async {
    await mount(tester);
    await fetch(tester, 'todos');
    await openOn(tester, 'todos');
    // Wide enough that the summary is narrower than the inspector.
    tester.view.physicalSize = const Size(3000, 800);
    await tester.pumpAndSettle();

    final inspectorLeft = tester.getTopLeft(find.byType(QueryInspector)).dx;
    final invalidateLeft =
        tester.getTopLeft(inInspector(find.text('Invalidate'))).dx;
    // Only the padding and the button's own inset separate them.
    expect(invalidateLeft - inspectorLeft, lessThan(48));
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

  Finder editor() => find.descendant(
        of: find.byType(NodeDetail),
        matching: find.byType(TextField),
      );

  Future<void> select(WidgetTester tester, String line) async {
    await tester
        .tap(inInspector(find.textContaining(line, findRichText: true)));
    await tester.pumpAndSettle();
  }

  Future<void> editLeaf(WidgetTester tester, String line, String text) async {
    await select(tester, line);
    await tester.tap(find.byTooltip('Edit value'));
    await tester.pumpAndSettle();
    await tester.enterText(editor(), text);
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

    await editLeaf(tester, 'title: ', 'Buy bread');
    expect(
      client.getQueryData<Map<String, dynamic>>(['todo'])!['title'],
      'Buy bread',
    );
    expect(editor(), findsNothing);
  });

  testWidgets('an infinite query says why it is read only', (tester) async {
    // Plain JSON pages: read only all the same, the edit path writes with
    // setQueryData, which an InfiniteData does not go through.
    client.setInfiniteQueryData<List<int>, int>(
      ['feed'],
      InfiniteData(pages: const [
        [1, 2],
      ], pageParams: const [
        0
      ]),
    );
    await mount(tester);
    await openOn(tester, 'feed');

    expect(
      inInspector(find.textContaining('Read only: infinite query pages')),
      findsOneWidget,
    );
    await select(tester, 'pages: ');
    expect(find.byTooltip('Copy value'), findsOneWidget);
    expect(find.byTooltip('Edit value'), findsNothing);
  });

  testWidgets('a typed model is read only', (tester) async {
    client.setQueryData<_Todo>(['model'], const _Todo());
    await mount(tester);
    await openOn(tester, 'model');

    expect(
        inInspector(find.textContaining('Read only: _Todo')), findsOneWidget);
    await select(tester, 'Buy milk');
    expect(find.byTooltip('Copy value'), findsOneWidget);
    expect(find.byTooltip('Edit value'), findsNothing);
  });

  testWidgets('data shown through a toJson option is read only',
      (tester) async {
    await mount(tester);
    await tester.runAsync(
      () => client.fetchQuery<Map<String, dynamic>>(
        key: ['shaped'],
        fetcher: () async => {'raw': 1},
        options: QoraOptions(toJson: (data) => {'shown': 1}),
      ),
    );
    await openOn(tester, 'shaped');

    expect(inInspector(find.textContaining('toJson')), findsOneWidget);
    await select(tester, 'shown: ');
    expect(find.byTooltip('Edit value'), findsNothing);
  });

  testWidgets('a toJson that returns the data itself keeps it editable',
      (tester) async {
    await mount(tester);
    await tester.runAsync(
      () => client.fetchQuery<Map<String, dynamic>>(
        key: ['same'],
        fetcher: () async => {'n': 1},
        options: QoraOptions(toJson: (data) => data),
      ),
    );
    await openOn(tester, 'same');
    await select(tester, 'n: ');
    expect(find.byTooltip('Edit value'), findsOneWidget);
  });

  testWidgets('record data shows read only, with or without toJson',
      (tester) async {
    client.setQueryData<(int, String)>(['rec'], (1, 'a'));
    await mount(tester);
    await tester.runAsync(
      () => client.fetchQuery<(int, String)>(
        key: ['rec2'],
        fetcher: () async => (2, 'b'),
        options: QoraOptions(toJson: (data) => data),
      ),
    );
    for (final key in ['rec', 'rec2']) {
      await openOn(tester, key);
      expect(tester.takeException(), isNull, reason: key);
      expect(inInspector(find.textContaining('Read only')), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a list of models says it holds non-JSON values', (tester) async {
    client.setQueryData<List<_Todo>>(['todos'], const [_Todo()]);
    await mount(tester);
    await openOn(tester, 'todos');
    expect(
      inInspector(find.textContaining('contains values that are not JSON')),
      findsOneWidget,
    );
  });

  testWidgets('large JSON is read only with the real reason', (tester) async {
    client.setQueryData<List<dynamic>>([
      'big'
    ], [
      for (var i = 0; i < 5000; i++) {'a': 1, 'b': 2, 'c': 3, 'd': 4},
    ]);
    await mount(tester);
    await openOn(tester, 'big');
    expect(inInspector(find.textContaining('too large')), findsOneWidget);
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

  testWidgets('an edit is dropped with a notice when its value changes',
      (tester) async {
    client.setQueryData<Map<String, dynamic>>(['todo'], {'title': 'a'});
    await mount(tester);
    await openOn(tester, 'todo');
    await select(tester, 'title: ');
    await tester.tap(find.byTooltip('Edit value'));
    await tester.pumpAndSettle();
    expect(editor(), findsOneWidget);

    client.setQueryData<Map<String, dynamic>>(['todo'], {'title': 'b'});
    await tester.pumpAndSettle();
    expect(editor(), findsNothing);
    expect(find.textContaining('changed while you edited'), findsOneWidget);
  });

  testWidgets('open branches survive switching tabs', (tester) async {
    client.setQueryData<Map<String, dynamic>>([
      'profile'
    ], {
      'user': {'name': 'Ada'},
    });
    await mount(tester, height: 1200);
    await openOn(tester, 'profile');
    await select(tester, 'user: ');
    expect(inInspector(find.textContaining('Ada', findRichText: true)),
        findsWidgets);

    await tester.tap(find.text('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Data'));
    await tester.pumpAndSettle();
    expect(inInspector(find.textContaining('name: ', findRichText: true)),
        findsOneWidget);
  });
}
