import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora_devtools_overlay/src/ui/shared/json_viewer.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
        home: Scaffold(body: SizedBox(height: 400, child: child)),
      );

  testWidgets('a virtualized viewer builds only the visible lines',
      (tester) async {
    final data = [for (var i = 0; i < 10000; i++) 'item $i'];
    await tester.pumpWidget(host(JsonViewer(data: data, virtualized: true)));

    expect(find.textContaining('item 0'), findsOneWidget);
    expect(find.textContaining('item 9999'), findsNothing);
    expect(find.byType(Text).evaluate().length, lessThan(60));
  });

  testWidgets('a branch expands and collapses on tap', (tester) async {
    await tester.pumpWidget(host(const JsonViewer(
      data: {
        'user': {'name': 'Ada'},
      },
    )));
    expect(find.textContaining('Ada'), findsNothing);
    expect(find.textContaining('1 keys'), findsOneWidget);

    await tester.tap(find.textContaining('1 keys'));
    await tester.pump();

    expect(find.textContaining('Ada'), findsOneWidget);
  });

  test('the copied text survives values JSON cannot encode', () {
    expect(jsonViewerCopyText({'x': double.nan}), contains('NaN'));
  });

  testWidgets('a key with a slash does not open a nested branch',
      (tester) async {
    await tester.pumpWidget(host(const JsonViewer(
      data: {
        'a/b': {'slashed': 1},
        'a': {
          'b': {'nested': 2},
        },
      },
    )));
    await tester.tap(find.textContaining('1 keys').last); // 'a'
    await tester.pump();
    // Open a > b.
    await tester.tap(find.textContaining('1 keys').last);
    await tester.pump();

    expect(find.textContaining('nested'), findsOneWidget);
    expect(find.textContaining('slashed'), findsNothing);
  });

  testWidgets('deep nesting fits a narrow panel', (tester) async {
    Object? data = 'leaf';
    for (var i = 0; i < 40; i++) {
      data = {'k$i': data};
    }
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 300,
          height: 600,
          child: JsonViewer(data: data, autoExpandDepth: 50, virtualized: true),
        ),
      ),
    ));

    // Lines 21 to 29 are visible, deeper than the panel width allows.
    expect(tester.takeException(), isNull);
    expect(find.textContaining('k20'), findsOneWidget);
  });
}
