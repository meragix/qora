import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/ui/fab/qora_fab.dart';
import 'package:qora_devtools_overlay/src/ui/panel/layout/panel_body.dart';
import 'package:qora_devtools_overlay/src/ui/panel/layout/qora_panel.dart';

void main() {
  late QoraClient client;
  var appTaps = 0;

  setUp(() {
    client = QoraClient();
    appTaps = 0;
  });

  tearDown(() => client.dispose());

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.reset);
  }

  void desktop(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpOverlay(WidgetTester tester) => tester.pumpWidget(
        QoraDevtoolsOverlay(
          client: client,
          child: Stack(children: [
            Positioned(
              left: 10,
              top: 10,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => appTaps++,
                child: const SizedBox(width: 50, height: 50),
              ),
            ),
          ]),
        ),
      );

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byType(QoraFab));
    await tester.pumpAndSettle();
  }

  Rect panelRect(WidgetTester tester) =>
      tester.getRect(find.byKey(QoraPanel.surfaceKey));

  group('phone', () {
    testWidgets('the panel opens as a sheet at 70 % of the safe height',
        (tester) async {
      phone(tester);
      await pumpOverlay(tester);
      await open(tester);

      final rect = panelRect(tester);
      expect(rect.bottom, 844);
      expect(rect.height, closeTo((844 - 47) * 0.7, 0.5));
    });

    testWidgets('the handle snaps the sheet to full height, then closes it',
        (tester) async {
      phone(tester);
      await pumpOverlay(tester);
      await open(tester);

      await tester.timedDrag(find.byKey(QoraPanel.sheetHandleKey),
          const Offset(0, -300), const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(panelRect(tester).top, 47);

      await tester.timedDrag(find.byKey(QoraPanel.sheetHandleKey),
          const Offset(0, 700), const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(find.byKey(QoraPanel.surfaceKey), findsNothing);
      expect(find.byType(QoraFab), findsOneWidget);
    });

    testWidgets('the keyboard lifts the sheet', (tester) async {
      phone(tester);
      await pumpOverlay(tester);
      await open(tester);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(panelRect(tester).bottom, 544);
    });

    testWidgets('the content stays above the home indicator', (tester) async {
      phone(tester);
      await pumpOverlay(tester);
      await open(tester);

      expect(tester.getRect(find.byType(PanelBody)).bottom, 844 - 34);
    });

    testWidgets('the launcher snaps to the nearest edge and keeps its place',
        (tester) async {
      phone(tester);
      await pumpOverlay(tester);

      await tester.drag(find.byType(QoraFab), const Offset(-300, -300));
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(QoraFab));
      expect(rect.left, 16);

      await open(tester);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(QoraFab)), rect);
    });
  });

  group('large screen', () {
    testWidgets('the panel docks to the edge picked in the header',
        (tester) async {
      desktop(tester);
      await pumpOverlay(tester);
      await open(tester);
      expect(panelRect(tester), const Rect.fromLTRB(0, 320, 1200, 800));

      await tester.tap(find.byTooltip('Dock position'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Right'));
      await tester.pumpAndSettle();
      expect(panelRect(tester), const Rect.fromLTRB(720, 0, 1200, 800));
    });

    testWidgets('dragging the inner edge resizes the panel and the size stays',
        (tester) async {
      desktop(tester);
      await pumpOverlay(tester);
      await open(tester);

      await tester.timedDrag(find.byKey(QoraPanel.resizeHandleKey),
          const Offset(0, -100), const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(panelRect(tester).top, closeTo(220, 0.01));

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await open(tester);
      expect(panelRect(tester).top, closeTo(220, 0.01));
    });

    testWidgets('the app stays interactive around a docked panel',
        (tester) async {
      desktop(tester);
      await pumpOverlay(tester);
      await open(tester);

      await tester.tapAt(const Offset(35, 35));
      expect(appTaps, 1);
    });

    testWidgets('a side panel narrower than 600 uses the phone layout',
        (tester) async {
      desktop(tester);
      await pumpOverlay(tester);
      await open(tester);
      expect(find.text('Select a query to inspect'), findsOneWidget);

      await tester.tap(find.byTooltip('Dock position'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Right'));
      await tester.pumpAndSettle();
      expect(find.text('Select a query to inspect'), findsNothing);
    });
  });
}
