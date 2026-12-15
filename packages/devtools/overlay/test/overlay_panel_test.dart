import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';
import 'package:qora_devtools_overlay/src/features/queue/queue_inspector.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutation_row.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_tab.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_row.dart';
import 'package:qora_devtools_overlay/src/features/queue/queue_row.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

class _Todo {
  const _Todo(this.title);
  final String title;
  Map<String, Object?> toJson() => {'title': title};
}

void main() {
  late QoraClient client;

  setUp(() {
    client = QoraClient(
      config: const QoraClientConfig(
        defaultOptions: QoraOptions(retryCount: 0),
      ),
    );
    client.registerMutation<void, _Todo>(
      'todos.save',
      mutator: (todo, meta) async => throw StateError('refused by server'),
      variables: QoraSerializer(
        toJson: (todo) => todo.toJson(),
        fromJson: (json) => _Todo((json as Map)['title'] as String),
      ),
      isPermanent: (_) => true,
    );
  });

  tearDown(() => client.dispose());

  void largeScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> openPanel(WidgetTester tester) async {
    largeScreen(tester);
    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      child: const SizedBox.expand(),
    ));
    await tester.tap(find.text('Q'));
    await tester.pumpAndSettle();
  }

  // The call is also listed in the Mutations tab and the timeline.
  final queueRow = find.descendant(
    of: find.byType(QueueRow),
    matching: find.text('todos.save'),
  );

  Future<void> queueRefusedTodo(WidgetTester tester) async {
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
    await tester.runAsync(() => controller.mutate(const _Todo('Buy milk')));
    await tester.pumpAndSettle();
  }

  testWidgets('tabs are in sentence case and count their rows', (tester) async {
    await openPanel(tester);
    expect(find.text('Qora'), findsOneWidget);
    expect(find.text('Queries (0)'), findsOneWidget);
    expect(find.text('Mutations (0)'), findsOneWidget);
    expect(find.text('Queue (0)'), findsOneWidget);

    client.setQueryData<int>(['todos'], 1);
    await tester.pumpAndSettle();
    expect(find.text('Queries (1)'), findsOneWidget);

    await queueRefusedTodo(tester);
    expect(find.text('Queue (1)'), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('tab labels are whole and on one line at text scale $scale',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openPanel(tester);
      for (final label in ['Queries (0)', 'Mutations (0)', 'Queue (0)']) {
        final paragraph =
            tester.renderObject<RenderParagraph>(find.text(label));
        final lines = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: label.length),
            )
            .map((box) => box.top)
            .toSet();
        expect(lines, hasLength(1), reason: '"$label" wraps');
        // Laid out at its natural width: neither squeezed nor clipped.
        expect(
          paragraph.size.width,
          closeTo(paragraph.getMaxIntrinsicWidth(double.infinity), 0.5),
          reason: '"$label" is narrowed',
        );
        expect(
          tester.getRect(find.text(label)).width,
          paragraph.size.width,
          reason: '"$label" is scaled',
        );
      }
    });
  }

  testWidgets('a header menu closes on a tap outside it', (tester) async {
    // The overlay usually wraps MaterialApp, so nothing above the panel
    // reports taps outside a menu: the panel has to provide that itself.
    largeScreen(tester);
    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      // Hit testable, like a real app, so a tap on it reaches the host.
      child: const ColoredBox(color: Colors.white, child: SizedBox.expand()),
    ));
    await tester.tap(find.text('Q'));
    await tester.pumpAndSettle();

    for (final (name, outside) in [
      ('panel title', () => tester.tap(find.text('Qora'))),
      ('app', () => tester.tapAt(const Offset(20, 20))),
    ]) {
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Hide inactive queries'), findsOneWidget);

      await outside();
      await tester.pumpAndSettle();
      expect(find.text('Hide inactive queries'), findsNothing,
          reason: 'tap on the $name');
    }
  });

  testWidgets('the Queue tab lists a failed call with its error',
      (tester) async {
    await openPanel(tester);
    await queueRefusedTodo(tester);

    // The tab bar scrolls when the labels are wider than the column.
    await tester.ensureVisible(find.textContaining('Queue ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Queue ('));
    await tester.pumpAndSettle();
    expect(queueRow, findsOneWidget);
    expect(find.textContaining('failed'), findsOneWidget);

    await tester.tap(queueRow);
    await tester.pumpAndSettle();
    expect(find.text('Queue inspector'), findsOneWidget);
    expect(find.text('Last error'), findsOneWidget);
    expect(find.textContaining('refused by server'), findsWidgets);
    // Touch-size header and tabs (the test platform is Android) push the
    // variables below the fold of the lazy list.
    await tester.scrollUntilVisible(
      find.textContaining('Buy milk'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(QueueInspector),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.textContaining('Buy milk'), findsOneWidget);
    expect(find.text(client.mutationQueue.entries.single.mutationId),
        findsOneWidget);
  });

  testWidgets('a call that leaves the queue says so in the inspector',
      (tester) async {
    await openPanel(tester);
    await queueRefusedTodo(tester);
    // The tab bar scrolls when the labels are wider than the column.
    await tester.ensureVisible(find.textContaining('Queue ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Queue ('));
    await tester.pumpAndSettle();
    await tester.tap(queueRow);
    await tester.pumpAndSettle();

    client.mutationQueue
        .discard(client.mutationQueue.entries.single.mutationId);
    await tester.pumpAndSettle();

    expect(find.textContaining('This call left the queue'), findsOneWidget);
  });

  testWidgets('a failed fetch shows an error row with its actions',
      (tester) async {
    await openPanel(tester);
    await tester.runAsync(
      () => client.fetchQuery<int>(
        key: ['todos'],
        fetcher: () async => throw StateError('boom'),
      ).catchError((Object _) => 0),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('todos').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('Error · ', findRichText: true), findsOneWidget);
    expect(find.textContaining('boom'), findsOneWidget);
    expect(find.text('Invalidate'), findsOneWidget);
    expect(find.text('Refetch'), findsNothing);
  });

  testWidgets('a new client while the panel is open shows its queries',
      (tester) async {
    await openPanel(tester);
    // Created in the test zone, so its GC timer must end with the test.
    final other = QoraClient();
    other.setQueryData(const ['other'], 1);

    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: other,
      child: const SizedBox.expand(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('other'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    other.dispose();
  });

  testWidgets('setQueryData shows a row with its data as JSON', (tester) async {
    await openPanel(tester);
    client.setQueryData(const ['todo'], const _Todo('Buy milk'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('todo').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Data'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Buy milk'), findsOneWidget);
  });

  testWidgets('the launcher counts an infinite query loading a page',
      (tester) async {
    largeScreen(tester);
    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      child: const SizedBox.expand(),
    ));
    client.updateInfiniteQueryState<int, int>(
      ['feed'],
      const InfiniteLoading(),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('the launcher counts running fetches', (tester) async {
    largeScreen(tester);
    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      child: const SizedBox.expand(),
    ));
    final gate = Completer<int>();
    final future =
        client.fetchQuery<int>(key: ['n'], fetcher: () => gate.future);
    // One frame delivers the count, the next one renders it.
    await tester.pump();
    await tester.pump();
    expect(find.text('1'), findsOneWidget);

    gate.complete(1);
    await tester.runAsync(() => future);
    await tester.pump();
    await tester.pump();
    expect(find.text('1'), findsNothing);
  });

  testWidgets('the panel follows a light platform brightness', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await openPanel(tester);

    final panels = tester.widgetList<Material>(find.byType(Material));
    expect(
      panels.map((m) => m.color),
      contains(DevtoolsColorTokens.light.panel),
    );
  });

  testWidgets('a registered mutation is listed under its mutationKey',
      (tester) async {
    await openPanel(tester);
    await queueRefusedTodo(tester);
    // The tab bar scrolls when the labels are wider than the column.
    await tester.ensureVisible(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(MutationRow),
        matching: find.text('todos.save'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('on a phone, Back slides the list in from the left',
      (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(QoraDevtoolsOverlay(
      client: client,
      child: const SizedBox.expand(),
    ));
    await tester.tap(find.text('Q'));
    await tester.pumpAndSettle();
    client.setQueryData<int>(['todos'], 1);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(QueryRow));
    await tester.pumpAndSettle();

    final inspectorAtRest = tester.getTopLeft(find.text('Inspector')).dx;
    await tester.tap(find.text('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    // Mid-transition: the list comes back from where it left, the left edge.
    expect(tester.getTopLeft(find.byType(QueriesTab)).dx, lessThan(0));
    // The inspector leaves the way it came in, by the right edge.
    expect(
      tester.getTopLeft(find.text('Inspector')).dx,
      greaterThan(inspectorAtRest),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(QueriesTab)).dx, 0);
  });

  testWidgets('switching between docked and phone layouts keeps the panel',
      (tester) async {
    await openPanel(tester);
    // The tab bar scrolls when the labels are wider than the column.
    await tester.ensureVisible(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();

    // A browser window resized across the breakpoint rebuilds the panel
    // under another parent; its Overlay must not be left holding the
    // content entry.
    for (final width in [390.0, 1200.0, 390.0]) {
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'at width $width');
      expect(find.text('Qora'), findsOneWidget);
    }
  });

  testWidgets('empty lists show a centred message clear of the edges',
      (tester) async {
    await openPanel(tester);

    void expectCentred(Finder message) {
      expect(tester.widget<Text>(message).textAlign, TextAlign.center);
      expect(tester.getRect(message).left, greaterThanOrEqualTo(24));
    }

    expectCentred(find.textContaining('No queries in the cache'));
    // The tab bar scrolls when the labels are wider than the column.
    await tester.ensureVisible(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();
    expectCentred(find.textContaining('No mutations yet'));
  });

  testWidgets('a settled mutation keeps its variables; a plain key shows',
      (tester) async {
    await openPanel(tester);
    final save = MutationController<String, Map<String, Object?>, void>(
      mutator: (_) async => 'saved',
      tracker: client,
      // A String queryKey reaches trackers as is, not JSON-encoded.
      metadata: const {'queryKey': 'createPost'},
    );
    addTearDown(save.dispose);
    await tester.runAsync(() => save.mutate({'title': 'Hello'}));
    await tester.pumpAndSettle();

    // The tab bar scrolls when the labels are wider than the column.
    await tester.ensureVisible(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('createPost').first);
    await tester.pumpAndSettle();
    expect(find.text('success'), findsOneWidget);

    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.textContaining('title'), findsWidgets);
    expect(find.textContaining('Hello'), findsWidgets);
    expect(find.textContaining('saved'), findsWidgets);
  });

  testWidgets('no action or tab that does nothing is shown', (tester) async {
    await openPanel(tester);
    client.setQueryData(const ['todos'], const ['a']);
    final pending = Completer<void>();
    final running = MutationController<void, String, void>(
      mutator: (_) => pending.future,
      tracker: client,
      metadata: const {'queryKey': '["todos"]'},
    );
    final failing = MutationController<void, String, void>(
      mutator: (_) async => throw StateError('refused'),
      tracker: client,
      metadata: const {'queryKey': '["users"]'},
    );
    addTearDown(running.dispose);
    addTearDown(failing.dispose);
    unawaited(running.mutate('a'));
    // 0.3.0 showed Retry on a failed mutation, Pause and Cancel on a
    // pending one.
    await tester.runAsync(() => failing.mutate('b').catchError((_) {}));
    await tester.pumpAndSettle();

    await tester.tap(find.text('todos').first);
    await tester.pumpAndSettle();
    expect(find.text('Invalidate'), findsOneWidget);
    expect(find.text('Refetch'), findsNothing);
    expect(find.text('Is invalidated:'), findsNothing);

    // The tab bar scrolls when the labels are wider than the column.
    await tester.ensureVisible(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Mutations ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('users').first);
    await tester.pumpAndSettle();
    expect(find.text('error'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);

    await tester.tap(find.textContaining('todos').first);
    await tester.pumpAndSettle();
    expect(find.text('Pause'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Retry count'), findsNothing);

    expect(find.text('Widget tree'), findsNothing);
    expect(find.text('Data diff'), findsNothing);
    pending.complete();
    await tester.pumpAndSettle();
  });
}
