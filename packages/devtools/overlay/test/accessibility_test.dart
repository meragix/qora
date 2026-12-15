import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_explorer.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutation_row.dart';
import 'package:qora_devtools_overlay/src/features/queue/queue_row.dart';

/// Tappable semantics nodes smaller than [min] on either side.
///
/// Stricter than `androidTapTargetGuideline`, which skips every node that
/// touches the edge of a scrollable: that exempts the header chips, list
/// rows and toolbars, which are most of the panel. Sizes come from the
/// render object that owns each node, before clipping, so a button half
/// scrolled out of view still counts at its full size.
///
/// JSON tree rows are the one exception: they span the whole width and are
/// [jsonRowHeight] tall, a density trade-off made on purpose.
List<String> smallTargets(WidgetTester tester, double min) {
  final rowHeight = jsonRowHeight(defaultTargetPlatform);
  final viewWidth =
      tester.view.physicalSize.width / tester.view.devicePixelRatio;
  final found = <String>[];
  void visit(RenderObject object) {
    object.visitChildren(visit);
    final node = object.debugSemantics;
    if (node == null || node.isMergedIntoParent) return;
    final data = node.getSemanticsData();
    if (data.flagsCollection.isHidden) return;
    if (!data.hasAction(SemanticsAction.tap) &&
        !data.hasAction(SemanticsAction.longPress)) {
      return;
    }
    final size = object.semanticBounds.size;
    if (size.height == rowHeight && size.width > viewWidth * 0.8) return;
    if (size.width < min - 0.01 || size.height < min - 0.01) {
      final name = [data.label, data.tooltip, data.value]
          .where((s) => s.isNotEmpty)
          .join(' / ');
      found.add('"$name" ${size.width.toStringAsFixed(0)}x'
          '${size.height.toStringAsFixed(0)}');
    }
  }

  for (final view in tester.binding.renderViews) {
    visit(view);
  }
  return found;
}

class _Todo {
  const _Todo(this.title);
  final String title;
}

void main() {
  late QoraClient client;

  setUp(() {
    client = QoraClient(
      config: const QoraClientConfig(
        defaultOptions: QoraOptions(retryCount: 0),
      ),
    );
    client.setQueryData<Map<String, Object?>>(
        ['todos', 1], {'title': 'a', 'done': false});
    client.registerMutation<void, _Todo>(
      'todos.save',
      mutator: (todo, meta) async => throw StateError('refused'),
      variables: QoraSerializer(
        toJson: (todo) => {'title': todo.title},
        fromJson: (json) => _Todo((json as Map)['title'] as String),
      ),
      isPermanent: (_) => true,
    );
  });

  // One failed mutation, kept in the queue as refused.
  Future<void> failMutation(WidgetTester tester) async {
    final controller = MutationController<void, _Todo, void>(
      options: const MutationOptions(
        mutationKey: 'todos.save',
        offlineQueue: true,
      ),
      registry: client.mutationRegistry,
      mutationQueue: client.mutationQueue,
      tracker: client,
    );
    addTearDown(controller.dispose);
    await tester.runAsync(() => controller.mutate(const _Todo('milk')));
    await tester.pumpAndSettle();
  }

  tearDown(() => client.dispose());

  Future<void> openOnPhone(WidgetTester tester, {double height = 844}) async {
    tester.view.physicalSize = Size(390, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      child: const SizedBox.expand(),
    ));
    await tester.tap(find.text('Q'));
    await tester.pumpAndSettle();
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('every target is at least 48 dp on ${platform.name}',
        (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final semantics = tester.ensureSemantics();
      await openOnPhone(tester);
      await failMutation(tester);

      final failures = <String, List<String>>{};
      void check(String screen) {
        final small = smallTargets(tester, kMinInteractiveDimension);
        if (small.isNotEmpty) failures[screen] = small;
      }

      check('queries');
      await tester.tap(find.textContaining('todos').first);
      await tester.pumpAndSettle();
      check('query details');
      await tester.tap(find.bySemanticsLabel('Timeline').last);
      await tester.pumpAndSettle();
      check('timeline');
      await tester.tap(find.bySemanticsLabel('Back').last);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Back').last);
      await tester.pumpAndSettle();
      for (final (tab, row) in [
        ('Mutations', MutationRow),
        ('Queue', QueueRow),
      ]) {
        // The tab bar scrolls when the labels are wider than the column.
        await tester.ensureVisible(find.textContaining('$tab (').first);
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('$tab (').first);
        await tester.pumpAndSettle();
        check(tab);
        await tester.tap(find.byType(row).first);
        await tester.pumpAndSettle();
        check('$tab details');
        await tester.tap(find.bySemanticsLabel('Back').last);
        await tester.pumpAndSettle();
      }

      expect(failures, isEmpty);
      semantics.dispose();
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets(
      'chips, explorer buttons and Back can be pressed by a screen '
      'reader', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final semantics = tester.ensureSemantics();
    // Tall enough for the explorer toolbar despite the test font, whose
    // square glyphs make every label wider and wrap more than on a device.
    await openOnPhone(tester, height: 1400);

    Future<void> press(Pattern label) async {
      final node = find.semantics.byLabel(label);
      expect(
        tester.getSemantics(find.bySemanticsLabel(label).first),
        isSemantics(isButton: true, hasTapAction: true),
        reason: '$label',
      );
      tester.semantics.tap(node);
      await tester.pumpAndSettle();
    }

    await press(RegExp('^Filter by Fresh'));
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Filter by Fresh'))),
      isSemantics(isSelected: true),
    );
    await press(RegExp('^Filter by Fresh'));

    await tester.tap(find.textContaining('todos').first);
    await tester.pumpAndSettle();
    await press('Collapse all');
    expect(find.text('title'), findsNothing);

    await press('Back');
    expect(find.textContaining('Queries ('), findsOneWidget);

    semantics.dispose();
    debugDefaultTargetPlatformOverride = null;
  });
}
