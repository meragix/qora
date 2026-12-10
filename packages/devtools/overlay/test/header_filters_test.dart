import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/ui/fab/qora_fab.dart';
import 'package:qora_devtools_overlay/src/ui/panel/layout/qora_panel.dart';
import 'package:qora_devtools_overlay/src/ui/panel/list/queries/queries_tab.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_theme.dart';

void main() {
  late QoraClient client;

  setUp(() {
    client = QoraClient(
      config: const QoraClientConfig(
        defaultOptions: QoraOptions(retryCount: 0),
      ),
    );
  });

  tearDown(() => client.dispose());

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      child: const SizedBox.expand(),
    ));
    await tester.tap(find.byType(QoraFab));
    await tester.pumpAndSettle();
  }

  /// An error row 'zeta' and an inactive row 'alpha'.
  Future<void> seed(WidgetTester tester) async {
    client.setQueryData<int>(['alpha'], 1);
    await tester.runAsync(
      () => client.fetchQuery<int>(
        key: ['zeta'],
        fetcher: () async => throw StateError('boom'),
      ).catchError((Object _) => 0),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String tooltip, String item) async {
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();
  }

  /// The row with [label] in the Queries list; the timeline shows keys too.
  Finder row(String label) => find.descendant(
        of: find.byType(QueriesTab),
        matching: find.text(label),
      );

  double rowY(WidgetTester tester, String label) =>
      tester.getTopLeft(row(label)).dy;

  Color panelColor(WidgetTester tester) =>
      tester.widget<Material>(find.byKey(QoraPanel.surfaceKey)).color!;

  testWidgets('chips count every status, zero included', (tester) async {
    await open(tester);
    await seed(tester);

    expect(find.text('Error 1'), findsOneWidget);
    expect(find.text('Inactive 1'), findsOneWidget);
    expect(find.text('Fresh 0'), findsOneWidget);
  });

  testWidgets('a chip narrows the list until tapped again', (tester) async {
    await open(tester);
    await seed(tester);

    await tester.tap(find.text('Error 1'));
    await tester.pumpAndSettle();
    expect(row('zeta'), findsOneWidget);
    expect(row('alpha'), findsNothing);

    await tester.tap(find.text('Error 1'));
    await tester.pumpAndSettle();
    expect(row('alpha'), findsOneWidget);
  });

  testWidgets('the sort menu orders the list', (tester) async {
    await open(tester);
    await seed(tester);
    // Status first: the error row is above the inactive one.
    expect(rowY(tester, 'zeta'), lessThan(rowY(tester, 'alpha')));

    await pick(tester, 'Sort: Status', 'Key');
    expect(rowY(tester, 'alpha'), lessThan(rowY(tester, 'zeta')));

    await pick(tester, 'Sort: Key', 'Reverse order');
    expect(rowY(tester, 'zeta'), lessThan(rowY(tester, 'alpha')));
  });

  testWidgets('hide inactive queries removes unobserved rows', (tester) async {
    await open(tester);
    await seed(tester);

    await pick(tester, 'Settings', 'Hide inactive queries');
    await tester.tapAt(const Offset(10, 10)); // close the menu
    await tester.pumpAndSettle();
    expect(row('alpha'), findsNothing);
    expect(row('zeta'), findsOneWidget);
  });

  testWidgets('the theme setting overrides the platform and stays',
      (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await open(tester);
    expect(panelColor(tester), DevtoolsColorTokens.dark.panel);

    await pick(tester, 'Settings', 'Light');
    expect(panelColor(tester), DevtoolsColorTokens.light.panel);

    await tester.tapAt(const Offset(10, 10)); // close the menu
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(QoraFab));
    await tester.pumpAndSettle();
    expect(panelColor(tester), DevtoolsColorTokens.light.panel);
  });
}
