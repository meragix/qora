import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/explorer_controller.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_explorer.dart';

void main() {
  Widget host(Widget child, {double width = 600}) => MaterialApp(
        home: Scaffold(
          body: SizedBox(width: width, height: 500, child: child),
        ),
      );

  Finder row(String text) => find.textContaining(text, findRichText: true);

  String? clipboard;
  setUp(() {
    clipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
  });

  testWidgets('a 10,000-item list opens in ranges and builds only what shows',
      (tester) async {
    final data = [for (var i = 0; i < 10000; i++) 'item $i'];
    await tester.pumpWidget(host(JsonExplorer(data: data, virtualized: true)));

    expect(row('[0 … 99]'), findsOneWidget);
    await tester.tap(row('[0 … 99]'));
    await tester.pump();

    expect(row('item 0'), findsOneWidget);
    expect(row('item 9999'), findsNothing);
    expect(find.byType(RichText).evaluate().length, lessThan(80));
  });

  testWidgets('tapping a branch opens it and shows it in the detail bar',
      (tester) async {
    await tester.pumpWidget(host(const JsonExplorer(
      data: {
        'user': {'name': 'Ada'},
      },
    )));
    expect(row('Ada'), findsNothing);
    expect(row('1 key'), findsOneWidget);

    await tester.tap(row('user'));
    await tester.pump();

    expect(row('name: "Ada"'), findsOneWidget);
    expect(row("['user']"), findsOneWidget);
    expect(row('Map, 1 keys'), findsOneWidget);
    // The bar shows the branch as JSON too, not only its size.
    expect(row('"name": "Ada"'), findsOneWidget);
  });

  testWidgets('copy value and copy path from the detail bar', (tester) async {
    await tester.pumpWidget(host(const JsonExplorer(
      data: {'title': 'Buy milk'},
    )));
    await tester.tap(row('title'));
    await tester.pump();

    await tester.tap(find.byTooltip('Copy value'));
    await tester.pump();
    expect(clipboard, 'Buy milk');

    await tester.tap(find.byTooltip('Copy path'));
    await tester.pump();
    expect(clipboard, "['title']");
  });

  testWidgets('search counts matches and opens the branch of each',
      (tester) async {
    await tester.pumpWidget(host(const JsonExplorer(
      data: {
        'user': {'name': 'Ada'},
        'team': {'lead': 'Ada'},
      },
      virtualized: true,
    )));
    await tester.enterText(find.byType(TextField), 'ada');
    await tester.pump();

    expect(find.text('1/2'), findsOneWidget);
    expect(row('name: '), findsOneWidget);
    expect(row('lead: '), findsOneWidget);

    await tester.tap(find.byTooltip('Next match'));
    await tester.pump();
    expect(find.text('2/2'), findsOneWidget);
  });

  testWidgets('arrow keys move the selection and open branches',
      (tester) async {
    await tester.pumpWidget(host(const JsonExplorer(
      data: {
        'a': 1,
        'b': {'c': 2},
      },
    )));
    await tester.tap(row('a: '));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(row("['b']"), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(row('c: 2'), findsOneWidget);
  });

  testWidgets('arrow keys typed in the search field stay in the field',
      (tester) async {
    await tester.pumpWidget(host(const JsonExplorer(
      data: {
        'user': {'name': 'Ada'},
      },
      virtualized: true,
    )));
    await tester.enterText(find.byType(TextField), 'ada');
    await tester.pump();
    expect(row("['user']['name']"), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(row("['user']['name']"), findsOneWidget);
  });

  testWidgets('the keyboard reaches and opens ranges', (tester) async {
    await tester.pumpWidget(host(JsonExplorer(
      data: [for (var i = 0; i < 250; i++) 'item $i'],
      virtualized: true,
    )));
    await tester.tap(row('[100 … 199]'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(row('[100]  String'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(row('item 100'), findsNothing);
  });

  testWidgets('a very short area does not overflow', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 90,
          child: JsonExplorer(
            data: const {'title': 'Buy milk'},
            virtualized: true,
            onEdit: (_, __) => null,
          ),
        ),
      ),
    ));
    await tester.tap(row('title'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a leaf is edited from the bar, never by the tap that selects it',
      (tester) async {
    final edits = <(List<Object>, Object?)>[];
    await tester.pumpWidget(host(JsonExplorer(
      data: const {'n': 1, 'done': false},
      onEdit: (path, value) {
        edits.add((path, value));
        return null;
      },
    )));
    await tester.tap(row('n: 1'));
    await tester.pump();
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.byTooltip('Edit value'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '5');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(edits.single.$1, ['n']);
    expect(edits.single.$2, 5);
    expect(find.byType(TextField), findsNothing);

    // A bool is two choices, applied on tap.
    await tester.tap(row('done: false'));
    await tester.pump();
    await tester.tap(find.byTooltip('Edit value'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ChoiceChip, 'true'));
    await tester.pump();
    expect(edits.last.$1, ['done']);
    expect(edits.last.$2, true);
  });

  testWidgets('the editor takes focus: Escape closes it without a click',
      (tester) async {
    await tester.pumpWidget(host(JsonExplorer(
      data: const {'n': 1, 'done': false},
      onEdit: (_, __) => null,
    )));
    for (final line in ['n: 1', 'done: false']) {
      await tester.tap(row(line));
      await tester.pump();
      await tester.tap(find.byTooltip('Edit value'));
      await tester.pump();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byTooltip('Edit value'), findsOneWidget, reason: line);
    }
  });

  testWidgets('focus goes back to the tree after cancel', (tester) async {
    await tester.pumpWidget(host(JsonExplorer(
      data: const {'n': 1},
      onEdit: (_, __) => null,
    )));
    await tester.tap(row('n: 1'));
    await tester.pump();
    await tester.tap(find.byTooltip('Edit value'));
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'JsonExplorer');
  });

  testWidgets('a draft dropped by new data leaves the search field focused',
      (tester) async {
    final controller = JsonExplorerController();
    addTearDown(controller.dispose);
    Widget explorer(Object data) => host(JsonExplorer(
          data: data,
          controller: controller,
          virtualized: true,
          onEdit: (_, __) => null,
        ));
    await tester.pumpWidget(explorer(const {'a': 1}));
    await tester.tap(row('a: 1'));
    await tester.pump();
    await tester.tap(find.byTooltip('Edit value'));
    await tester.pump();

    await tester.pumpWidget(explorer(const {'a': 2}));
    await tester.enterText(find.byType(TextField).first, 'x');
    await tester.pump();
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'JsonExplorer search',
    );
  });

  testWidgets('the editor stays when the area gets very short', (tester) async {
    Widget sized(double height) => MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: height,
              child: JsonExplorer(
                data: const {'n': 1},
                virtualized: true,
                onEdit: (_, __) => null,
              ),
            ),
          ),
        );
    await tester.pumpWidget(sized(300));
    await tester.tap(row('n: 1'));
    await tester.pump();
    await tester.tap(find.byTooltip('Edit value'));
    await tester.pump();

    await tester.pumpWidget(sized(30));
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Cmd+F focuses the search, and passes through without one',
      (tester) async {
    await tester.pumpWidget(host(const JsonExplorer(
      data: {'a': 1},
      virtualized: true,
    )));
    await tester.tap(row('a: 1'));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'JsonExplorer search',
    );

    var outer = 0;
    await tester.pumpWidget(host(CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): () =>
            outer++,
      },
      child: const JsonExplorer(data: {'a': 1}),
    )));
    await tester.tap(row('a: 1'));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(outer, 1);
  });

  testWidgets('tapping the current bool writes nothing', (tester) async {
    var edits = 0;
    await tester.pumpWidget(host(JsonExplorer(
      data: const {'done': false},
      onEdit: (_, __) {
        edits++;
        return null;
      },
    )));
    await tester.tap(row('done: false'));
    await tester.pump();
    await tester.tap(find.byTooltip('Edit value'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ChoiceChip, 'false'));
    await tester.pump();
    expect(edits, 0);
    expect(find.widgetWithText(ChoiceChip, 'false'), findsNothing);
  });

  testWidgets('a notice alone can be dismissed', (tester) async {
    final controller = JsonExplorerController();
    addTearDown(controller.dispose);
    Widget explorer(Object data) => host(JsonExplorer(
          data: data,
          controller: controller,
          onEdit: (_, __) => null,
        ));
    await tester.pumpWidget(explorer(const {'a': 1}));
    await tester.tap(row('a: 1'));
    await tester.pump();
    await tester.tap(find.byTooltip('Edit value'));
    await tester.pump();

    await tester.pumpWidget(explorer(const {'b': 1}));
    expect(row('removed while you edited'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pump();
    expect(row('removed while you edited'), findsNothing);
  });

  testWidgets('a refused edit keeps the draft and says why', (tester) async {
    await tester.pumpWidget(host(JsonExplorer(
      data: const {'n': 1},
      onEdit: (_, __) => 'Nope.',
    )));
    await tester.tap(row('n: 1'));
    await tester.pump();
    await tester.tap(find.byTooltip('Edit value'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'abc');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(row('Enter a number'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '2');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Nope.'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('NaN cannot be edited', (tester) async {
    await tester.pumpWidget(host(JsonExplorer(
      data: const {'x': double.nan},
      onEdit: (_, __) => null,
    )));
    await tester.tap(row('x: NaN'));
    await tester.pump();
    expect(find.byTooltip('Edit value'), findsNothing);
    expect(find.byTooltip('Copy value'), findsOneWidget);
  });

  testWidgets('deep nesting fits a narrow panel', (tester) async {
    Object? data = 'leaf';
    for (var i = 0; i < 40; i++) {
      data = {'k$i': data};
    }
    await tester.pumpWidget(host(
      JsonExplorer(data: data, autoExpandDepth: 50, virtualized: true),
      width: 300,
    ));

    // Depth 13 is past the indent cap: it shows its depth instead.
    expect(tester.takeException(), isNull);
    expect(row('13 k26'), findsOneWidget); // Outermost key is k39.
  });
}
