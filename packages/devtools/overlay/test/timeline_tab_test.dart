import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/ui/panel/secondary/timeline_tab.dart';

void main() {
  late QoraClient client;

  setUp(() => client = QoraClient());
  tearDown(() => client.dispose());

  Future<void> openPanel(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      child: const SizedBox.expand(),
    ));
    await tester.tap(find.text('Q'));
    await tester.pumpAndSettle();
  }

  Finder rows() => find.byType(TimelineEventRow);

  testWidgets('pausing buffers events behind a pill that resumes',
      (tester) async {
    await openPanel(tester);
    client.setQueryData<int>(['a'], 1);
    await tester.pumpAndSettle();
    final before = tester.widgetList(rows()).length;

    await tester.tap(find.byTooltip('Pause timeline'));
    await tester.pump();
    client.invalidate(['a']);
    client.invalidate(['a']);
    await tester.pumpAndSettle();

    expect(tester.widgetList(rows()), hasLength(before));
    expect(find.text('2 new events'), findsOneWidget);
    expect(find.byTooltip('Resume timeline'), findsOneWidget);

    await tester.tap(find.text('2 new events'));
    await tester.pumpAndSettle();

    expect(find.text('2 new events'), findsNothing);
    expect(tester.widgetList(rows()), hasLength(before + 2));
    expect(find.byTooltip('Pause timeline'), findsOneWidget);
  });

  testWidgets('no pill while paused with nothing new', (tester) async {
    await openPanel(tester);

    await tester.tap(find.byTooltip('Pause timeline'));
    await tester.pumpAndSettle();

    expect(find.textContaining('new event'), findsNothing);
  });

  testWidgets('screen readers can press the pill and the toolbar buttons',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await openPanel(tester);
    client.setQueryData<int>(['a'], 1);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pause timeline'));
    await tester.pump();
    client.invalidate(['a']);
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel('1 new event, resume timeline'),
      findsOneWidget,
    );
    for (final label in ['Resume timeline', 'Clear all']) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(isButton: true, hasTapAction: true),
        reason: label,
      );
    }

    tester.semantics
        .tap(find.semantics.byLabel('1 new event, resume timeline'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pause timeline'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the filter clear button is a full-size, labelled target',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await openPanel(tester);
    await tester.enterText(
      find.descendant(
        of: find.byType(TimelineTab),
        matching: find.byType(TextField),
      ),
      'todos',
    );
    await tester.pumpAndSettle();

    final clear = find.byTooltip('Clear filter');
    expect(clear, findsOneWidget);
    // The test platform is Android: a 48 dp target.
    expect(tester.getSize(clear), const Size(48, 48));

    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Clear filter'), findsNothing);
    semantics.dispose();
  });
}
