// Golden images of the whole panel. Pixels differ between operating systems,
// so the references are made on Linux, like CI, and the test is skipped
// elsewhere. To update them after a visual change, either download the
// "overlay-goldens" artifact of the overlay goldens workflow run for your
// push, or run, from the repository root:
//
//   scripts/update-goldens.sh
//
// then look at the changed PNGs in test/goldens/ before committing them.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/shell/launcher/qora_fab.dart';

void main() {
  late QoraClient client;

  setUp(() {
    client = QoraClient();
    client.setQueryData<Map<String, Object?>>([
      'todos',
      1
    ], {
      'id': 1,
      'title': 'Buy milk',
      'done': false,
      'tags': ['home', 'errands'],
      'owner': {'name': 'Ada', 'email': null},
    });
    client.setQueryData<List<int>>(['scores'], [3, 1, 4]);
  });

  tearDown(() => client.dispose());

  Future<void> capture(
    WidgetTester tester, {
    required String name,
    required Size size,
    required Brightness brightness,
    required TargetPlatform platform,
  }) async {
    debugDefaultTargetPlatformOverride = platform;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    });

    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      // The app behind the panel, so its height and edges show.
      child: const SizedBox.expand(
        child: ColoredBox(color: Color(0xFF808080)),
      ),
    ));
    await tester.tap(find.byType(QoraFab));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('todos').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Buy milk', findRichText: true).last);
    await tester.pumpAndSettle();

    if (size.width >= 600) {
      // The pause pill, over the timeline column.
      await tester.tap(find.byTooltip('Pause timeline'));
      await tester.pump();
      client.invalidate(['scores']);
      await tester.pumpAndSettle();
    }

    await expectLater(
      find.byType(QoraDevtoolsOverlay),
      matchesGoldenFile('goldens/$name.png'),
    );
    debugDefaultTargetPlatformOverride = null;
  }

  // Goldens are made and checked on Linux only.
  final skip = !Platform.isLinux;

  for (final brightness in Brightness.values) {
    testWidgets('phone sheet, ${brightness.name}', skip: skip, (tester) async {
      await capture(
        tester,
        name: 'phone_${brightness.name}',
        size: const Size(390, 844),
        brightness: brightness,
        platform: TargetPlatform.android,
      );
    });

    testWidgets('docked panel, ${brightness.name}', skip: skip, (tester) async {
      await capture(
        tester,
        name: 'docked_${brightness.name}',
        size: const Size(1280, 800),
        brightness: brightness,
        platform: TargetPlatform.macOS,
      );
    });
  }
}
