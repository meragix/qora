import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/ui/fab/qora_fab.dart';
import 'package:qora_devtools_overlay/src/ui/panel/inspector/query/query_inspector.dart';
import 'package:qora_devtools_overlay/src/ui/panel/list/queries/queries_tab.dart';
import 'package:qora_devtools_overlay/src/ui/panel/secondary/timeline_tab.dart';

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
}
