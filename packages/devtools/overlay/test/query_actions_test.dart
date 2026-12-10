import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/shell/launcher/qora_fab.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_tab.dart';

void main() {
  late QoraClient client;

  setUp(() => client = QoraClient());
  tearDown(() => client.dispose());

  Future<void> openOn(WidgetTester tester, String label) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      child: const SizedBox.expand(),
    ));
    await tester.tap(find.byType(QoraFab));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(QueriesTab),
      matching: find.text(label),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('trigger error shows Restore, which puts the data back',
      (tester) async {
    client.setQueryData<int>(['todos'], 1);
    await openOn(tester, 'todos');
    expect(find.text('Mark stale'), findsNothing);
    expect(find.text('Simulate error'), findsNothing);

    await tester.tap(find.text('Trigger error'));
    await tester.pumpAndSettle();
    expect(client.getQueryState<int>(['todos']), isA<Failure<int>>());
    expect(find.text('Trigger loading'), findsNothing);

    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(client.getQueryState<int>(['todos']), isA<Success<int>>());
    expect(find.text('Trigger error'), findsOneWidget);
  });

  testWidgets('reset puts the query back in Initial', (tester) async {
    client.setQueryData<int>(['todos'], 1);
    await openOn(tester, 'todos');

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(client.getQueryState<int>(['todos']), isA<Initial<int>>());
  });
}
