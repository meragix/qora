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
}
