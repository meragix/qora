import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/qora_devtools_overlay.dart';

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

  testWidgets('the Queue tab lists a failed call with its error',
      (tester) async {
    await openPanel(tester);
    await queueRefusedTodo(tester);

    await tester.tap(find.text('QUEUE'));
    await tester.pumpAndSettle();
    expect(find.text('todos.save'), findsOneWidget);
    expect(find.textContaining('failed'), findsOneWidget);

    await tester.tap(find.text('todos.save'));
    await tester.pumpAndSettle();
    expect(find.text('QUEUE INSPECTOR'), findsOneWidget);
    expect(find.text('LAST ERROR'), findsOneWidget);
    expect(find.textContaining('refused by server'), findsWidgets);
    expect(find.textContaining('Buy milk'), findsOneWidget);
    expect(find.text(client.mutationQueue.entries.single.mutationId),
        findsOneWidget);
  });

  testWidgets('a call that leaves the queue says so in the inspector',
      (tester) async {
    await openPanel(tester);
    await queueRefusedTodo(tester);
    await tester.tap(find.text('QUEUE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('todos.save'));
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

    expect(find.text('error'), findsOneWidget);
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
    await tester.tap(find.text('DATA'));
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

  group('deprecated QoraInspector', () {
    // ignore: deprecated_member_use_from_same_package
    late OverlayTracker tracker;
    late QoraClient trackedClient;

    setUp(() {
      // ignore: deprecated_member_use_from_same_package
      tracker = OverlayTracker();
      trackedClient = QoraClient(tracker: tracker);
    });
    tearDown(() => trackedClient.dispose());

    Future<void> openInspector(WidgetTester tester, {QoraClient? with_}) async {
      largeScreen(tester);
      // ignore: deprecated_member_use_from_same_package
      await tester.pumpWidget(QoraInspector(
        tracker: tracker,
        client: with_,
        child: const SizedBox.expand(),
      ));
      await tester.tap(find.text('Q'));
      await tester.pumpAndSettle();
    }

    testWidgets('without a client, the tabs say how to enable them',
        (tester) async {
      await openInspector(tester);
      expect(find.textContaining('Pass client:'), findsOneWidget);

      await tester.tap(find.text('QUEUE'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pass client:'), findsWidgets);
    });

    testWidgets('no action or tab that does nothing is shown', (tester) async {
      await openInspector(tester, with_: trackedClient);
      trackedClient.setQueryData(const ['todos'], const ['a']);
      tracker.onMutationStarted('m1', '["todos"]', null);
      tracker.onMutationStarted('m2', '["users"]', null);
      // 0.3.0 showed Retry on a failed mutation, Pause and Cancel on a
      // pending one.
      tracker.onMutationSettled('m2', false, 'refused');
      await tester.pumpAndSettle();

      await tester.tap(find.text('todos').first);
      await tester.pumpAndSettle();
      expect(find.text('Invalidate'), findsOneWidget);
      expect(find.text('Refetch'), findsNothing);
      expect(find.text('Is Invalidated:'), findsNothing);

      await tester.tap(find.text('MUTATIONS'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('users').first);
      await tester.pumpAndSettle();
      expect(find.text('MUTATION INSPECTOR'), findsOneWidget);
      expect(find.text('ERROR'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);

      await tester.tap(find.textContaining('todos').first);
      await tester.pumpAndSettle();
      expect(find.text('Pause'), findsNothing);
      expect(find.text('Cancel'), findsNothing);
      expect(find.text('Retry Count'), findsNothing);

      expect(find.text('WIDGET TREE'), findsNothing);
      expect(find.text('DATA DIFF'), findsNothing);
    });
  });
}
