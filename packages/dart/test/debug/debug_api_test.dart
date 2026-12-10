import 'dart:async';

import 'package:qora/qora.dart';
import 'package:test/test.dart';

class _FakeConnectivity implements ConnectivityManager {
  final _controller = StreamController<NetworkStatus>.broadcast();
  NetworkStatus _status = NetworkStatus.online;

  @override
  NetworkStatus get currentStatus => _status;

  @override
  Stream<NetworkStatus> get statusStream => _controller.stream;

  @override
  Future<void> start() async {}

  @override
  void dispose() => _controller.close();

  void set(NetworkStatus status) {
    _status = status;
    _controller.add(status);
  }
}

/// Records hook names, and whether it was disposed.
class _NamedTracker implements QoraTracker {
  _NamedTracker(this.calls, this.name);

  final List<String> calls;
  final String name;
  bool disposed = false;

  @override
  bool get needsSerialization => false;

  @override
  void onQueryFetching(String key) => calls.add('$name fetching');

  @override
  void onQueryFetched(
    String key,
    Object? data,
    dynamic status, {
    int? staleTimeMs,
    int? gcTimeMs,
    int observerCount = 0,
    int? retryCount,
    String? dependsOnKey,
  }) =>
      calls.add('$name fetched');

  @override
  void onQueryCancelled(String key) {}

  @override
  void onQueryInvalidated(String key) {}

  @override
  void onQueryRemoved(String key) {}

  @override
  void onQueryMarkedStale(String key) {}

  @override
  void onMutationStarted(String id, String key, Object? variables) {}

  @override
  void onMutationSettled(String id, bool success, Object? result) {}

  @override
  void onOptimisticUpdate(String key, Object? optimisticData) {}

  @override
  void onCacheCleared() {}

  @override
  void dispose() => disposed = true;
}

String _describe(QueryCacheEvent e) =>
    '${e.type.name} ${e.key}${e.isInfinite ? ' infinite' : ''}';

void main() {
  late QoraClient client;
  late List<String> events;
  late StreamSubscription<String> sub;

  setUp(() {
    client = QoraClient(
      config: const QoraClientConfig(
        defaultOptions: QoraOptions(retryCount: 0),
      ),
    );
    events = [];
    sub = client.debugCacheEvents.map(_describe).listen(events.add);
  });

  tearDown(() async {
    await sub.cancel();
    client.dispose();
  });

  group('debugCacheEvents', () {
    test('a fetch adds the entry, then updates it', () async {
      await client.fetchQuery<int>(key: ['a'], fetcher: () async => 1);
      await pumpEventQueue();

      expect(events.first, 'added [a]');
      expect(events.skip(1), everyElement('updated [a]'));
      expect(events.length, greaterThan(1));
    });

    test('setQueryData on a new key adds and updates it', () async {
      client.setQueryData<int>(['a'], 1);
      await pumpEventQueue();

      expect(events, ['added [a]', 'updated [a]']);
    });

    test('removeQuery and clearCache remove entries', () async {
      client.setQueryData<int>(['a'], 1);
      client.setQueryData<int>(['b'], 2);
      client.setQueryData<int>(['c'], 3);
      client.updateInfiniteQueryState<int, int>(
        ['d'],
        const InfiniteInitial(),
      );
      await pumpEventQueue();
      events.clear();

      client.removeQuery(['a']);
      client.clearCache();
      await pumpEventQueue();

      expect(events, [
        'removed [a]',
        'removed [b]',
        'removed [c]',
        'removed [d] infinite',
      ]);
    });

    test('the GC timer removes an inactive entry', () async {
      final watch = client.watchQuery<int>(
        key: ['a'],
        fetcher: () async => 1,
        options: const QoraOptions(gcTime: Duration(milliseconds: 10)),
      ).listen((_) {});
      await pumpEventQueue();
      await watch.cancel();
      events.clear();

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(events, contains('removed [a]'));
    });

    test('markStale updates the entry', () async {
      client.setQueryData<int>(['a'], 1);
      await pumpEventQueue();
      events.clear();

      client.markStale(['a']);
      await pumpEventQueue();

      expect(events, ['updated [a]']);
    });

    test('closes when the client is disposed', () async {
      final done = Completer<void>();
      client.debugCacheEvents.listen(null, onDone: done.complete);

      client.dispose();

      await done.future.timeout(const Duration(seconds: 1));
    });
  });

  group('debugQuerySnapshot', () {
    test('returns null for an unknown key', () {
      expect(client.debugQuerySnapshot(['nope']), isNull);
      expect(client.debugQuerySnapshot(['nope'], infinite: true), isNull);
    });

    test('shows fetching while the fetch runs, then idle', () async {
      final gate = Completer<int>();
      final future = client.fetchQuery<int>(
        key: ['a'],
        fetcher: () => gate.future,
      );

      final during = client.debugQuerySnapshot(['a'])!;
      expect(during.state, isA<Loading<Object?>>());
      expect(during.fetchStatus, FetchStatus.fetching);

      gate.complete(1);
      await future;

      final after = client.debugQuerySnapshot(['a'])!;
      expect(after.state, isA<Success<Object?>>());
      expect(after.state.dataOrNull, 1);
      expect(after.fetchStatus, FetchStatus.idle);
      expect(after.options?.retryCount, 0);
    });

    test('a failed fetch shows Failure, not Loading', () async {
      await expectLater(
        client.fetchQuery<int>(
          key: ['a'],
          fetcher: () async => throw StateError('boom'),
        ),
        throwsStateError,
      );

      final snapshot = client.debugQuerySnapshot(['a'])!;
      expect(snapshot.state, isA<Failure<Object?>>());
      expect(snapshot.fetchStatus, FetchStatus.idle);
    });

    test('an entry set with setQueryData has no options', () {
      client.setQueryData<int>(['a'], 1);

      final snapshot = client.debugQuerySnapshot(['a'])!;
      expect(snapshot.state.dataOrNull, 1);
      expect(snapshot.options, isNull);
    });

    test('shows paused while offline', () async {
      final network = _FakeConnectivity();
      client.attachConnectivityManager(network);
      network.set(NetworkStatus.offline);
      await pumpEventQueue();

      final paused = client.fetchQuery<int>(
        key: ['a'],
        fetcher: () async => 1,
      );
      unawaited(paused.catchError((Object _) => 0));
      await pumpEventQueue();

      final snapshot = client.debugQuerySnapshot(['a'])!;
      expect(snapshot.fetchStatus, FetchStatus.paused);
      expect(snapshot.state, isA<Loading<Object?>>());
    });

    test('counts observers and sets gcAt only once inactive', () async {
      final watch = client
          .watchQuery<int>(key: ['a'], fetcher: () async => 1).listen((_) {});
      await pumpEventQueue();

      final observed = client.debugQuerySnapshot(['a'])!;
      expect(observed.observerCount, 1);
      expect(observed.gcAt, isNull);

      await watch.cancel();
      await pumpEventQueue();

      final inactive = client.debugQuerySnapshot(['a'])!;
      expect(inactive.observerCount, 0);
      expect(inactive.gcAt, isNotNull);
      expect(
        inactive.gcAt!.isAfter(DateTime.now().add(const Duration(minutes: 4))),
        isTrue,
      );
    });

    test('reports stale data and a markStale', () async {
      await client.fetchQuery<int>(
        key: ['fresh'],
        fetcher: () async => 1,
        options: const QoraOptions(staleTime: Duration(minutes: 5)),
      );
      expect(client.debugQuerySnapshot(['fresh'])!.isStale, isFalse);

      client.markStale(['fresh']);
      expect(client.debugQuerySnapshot(['fresh'])!.isStale, isTrue);
    });

    test('reading a snapshot does not count as an access', () async {
      client.setQueryData<int>(['a'], 1);
      final before = client.debugQuerySnapshot(['a'])!.lastAccessedAt;
      await Future<void>.delayed(const Duration(milliseconds: 5));

      client.debugQuerySnapshot(['a']);
      client.debugQuerySnapshots();

      expect(client.debugQuerySnapshot(['a'])!.lastAccessedAt, before);
    });

    test('maps an infinite query onto QoraState', () async {
      final data =
          InfiniteData<String, int>(pages: const ['p0'], pageParams: const [0]);
      client.updateInfiniteQueryState<String, int>(
        ['feed'],
        InfiniteSuccess(
          data: data,
          hasNextPage: true,
          hasPreviousPage: false,
          updatedAt: DateTime(2026),
          isFetchingNextPage: true,
        ),
      );

      final snapshot = client.debugQuerySnapshot(['feed'], infinite: true)!;
      expect(snapshot.isInfinite, isTrue);
      expect(snapshot.state, isA<Success<Object?>>());
      expect(snapshot.state.dataOrNull, same(data));
      expect(snapshot.fetchStatus, FetchStatus.fetching);
      expect(client.debugQuerySnapshot(['feed']), isNull);
    });

    test('debugQuerySnapshots lists regular then infinite queries', () {
      client.updateInfiniteQueryState<int, int>(
        ['feed'],
        const InfiniteLoading(),
      );
      client.setQueryData<int>(['a'], 1);

      final keys = [
        for (final s in client.debugQuerySnapshots())
          '${s.key}${s.isInfinite ? ' infinite' : ''}',
      ];
      expect(keys, ['[a]', '[feed] infinite']);
    });
  });

  group('addTracker', () {
    test('runs next to the constructor tracker', () async {
      final calls = <String>[];
      final base = _NamedTracker(calls, 'base');
      final added = _NamedTracker(calls, 'added');
      final client = QoraClient(tracker: base)..addTracker(added);
      addTearDown(client.dispose);

      await client.fetchQuery<int>(key: ['a'], fetcher: () async => 1);

      expect(calls, [
        'base fetching',
        'added fetching',
        'base fetched',
        'added fetched',
      ]);
    });

    test('removeTracker stops events and does not dispose', () async {
      final calls = <String>[];
      final added = _NamedTracker(calls, 'added');
      final client = QoraClient()..addTracker(added);
      addTearDown(client.dispose);

      expect(client.removeTracker(added), isTrue);
      expect(client.removeTracker(added), isFalse);
      await client.fetchQuery<int>(key: ['a'], fetcher: () async => 1);

      expect(calls, isEmpty);
      expect(added.disposed, isFalse);
    });

    test('the same tracker added twice receives each event once', () async {
      final calls = <String>[];
      final added = _NamedTracker(calls, 'added');
      final client = QoraClient()
        ..addTracker(added)
        ..addTracker(added);
      addTearDown(client.dispose);

      await client.fetchQuery<int>(key: ['a'], fetcher: () async => 1);

      expect(calls, ['added fetching', 'added fetched']);
    });

    test('setTracker after addTracker keeps the added tracker', () async {
      final calls = <String>[];
      final added = _NamedTracker(calls, 'added');
      final base = _NamedTracker(calls, 'base');
      final client = QoraClient()
        ..addTracker(added)
        ..setTracker(base);
      addTearDown(client.dispose);

      await client.fetchQuery<int>(key: ['a'], fetcher: () async => 1);

      expect(calls, [
        'base fetching',
        'added fetching',
        'base fetched',
        'added fetched',
      ]);
    });

    test('the constructor tracker cannot be removed', () {
      final base = _NamedTracker([], 'base');
      final client = QoraClient(tracker: base);
      addTearDown(client.dispose);

      expect(client.removeTracker(base), isFalse);
    });

    test('dispose disposes every attached tracker', () {
      final base = _NamedTracker([], 'base');
      final added = _NamedTracker([], 'added');
      QoraClient(tracker: base)
        ..addTracker(added)
        ..dispose();

      expect(base.disposed, isTrue);
      expect(added.disposed, isTrue);
    });
  });

  group('edge cases', () {
    test('removeQuery on an unknown key emits nothing', () async {
      final evicted = <List<dynamic>>[];
      final client = QoraClient(
        config: QoraClientConfig(onCacheEvict: evicted.add),
      );
      addTearDown(client.dispose);
      final events = <String>[];
      final sub = client.debugCacheEvents.map(_describe).listen(events.add);
      addTearDown(sub.cancel);

      client.removeQuery(['nope']);
      await pumpEventQueue();

      expect(events, isEmpty);
      // The user callback keeps firing as before.
      expect(evicted, [
        ['nope'],
      ]);
    });

    test('an infinite gcAt follows the armed timer', () async {
      final client = QoraClient(
        config: const QoraClientConfig(
          defaultOptions: QoraOptions(gcTime: Duration(milliseconds: 300)),
        ),
      );
      addTearDown(client.dispose);
      final watch = client.watchInfiniteState<int, int>(['inf']).listen((_) {});
      await pumpEventQueue();
      await watch.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      // Touches lastAccessedAt without moving the timer.
      client.updateInfiniteQueryState<int, int>(
        ['inf'],
        const InfiniteInitial(),
      );

      final gcAt = client.debugQuerySnapshot(['inf'], infinite: true)!.gcAt!;

      expect(
        gcAt.difference(DateTime.now()),
        lessThan(const Duration(milliseconds: 200)),
      );
    });

    test('an infinite entry never watched has no gcAt', () {
      client.updateInfiniteQueryState<int, int>(
        ['inf'],
        const InfiniteInitial(),
      );

      expect(client.debugQuerySnapshot(['inf'], infinite: true)!.gcAt, isNull);
    });

    test('a GC timer from before clearCache spares the new entry', () async {
      final client = QoraClient(
        config: const QoraClientConfig(
          defaultOptions: QoraOptions(gcTime: Duration(milliseconds: 30)),
        ),
      );
      addTearDown(client.dispose);
      final first = client.watchInfiniteState<int, int>(['i']).listen((_) {});
      addTearDown(first.cancel);
      await pumpEventQueue();
      client.clearCache();
      await pumpEventQueue();
      final second = client.watchInfiniteState<int, int>(['i']).listen((_) {});
      addTearDown(second.cancel);
      await pumpEventQueue();

      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(client.debugQuerySnapshot(['i'], infinite: true), isNotNull);
    });

    test('adding the constructor tracker again changes nothing', () async {
      final calls = <String>[];
      final base = _NamedTracker(calls, 'base');
      final client = QoraClient(tracker: base)..addTracker(base);

      await client.fetchQuery<int>(key: ['a'], fetcher: () async => 1);
      client.dispose();

      expect(calls, ['base fetching', 'base fetched']);
      expect(client.removeTracker(base), isFalse);
    });

    test('setTracker with an added tracker does not deliver twice', () async {
      final calls = <String>[];
      final tracker = _NamedTracker(calls, 't');
      final client = QoraClient()
        ..addTracker(tracker)
        ..setTracker(tracker);
      addTearDown(client.dispose);

      await client.fetchQuery<int>(key: ['a'], fetcher: () async => 1);

      expect(calls, ['t fetching', 't fetched']);
    });

    test('a fetch invalidate() detached still counts as fetching', () async {
      final gate = Completer<int>();
      final statuses = <FetchStatus>[];
      final status = client.watchFetchStatus(['a']).listen(statuses.add);
      addTearDown(status.cancel);
      final fetch =
          client.fetchQuery<int>(key: ['a'], fetcher: () => gate.future);
      await pumpEventQueue();

      client.invalidate(['a']);
      await pumpEventQueue();

      final running = client.debugQuerySnapshot(['a'])!.fetchStatus;
      expect(running, FetchStatus.fetching);
      expect(client.isFetchingCount, 1);
      expect(statuses.last, FetchStatus.fetching);

      gate.complete(1);
      await fetch;
      await pumpEventQueue();

      expect(client.debugQuerySnapshot(['a'])!.fetchStatus, FetchStatus.idle);
      expect(client.isFetchingCount, 0);
      expect(statuses.last, FetchStatus.idle);
    });

    test('the fetching count includes infinite queries', () async {
      final counts = <int>[];
      final sub = client.fetchingCountStream.listen(counts.add);
      addTearDown(sub.cancel);

      client.updateInfiniteQueryState<int, int>(
        ['inf'],
        const InfiniteLoading(),
      );
      expect(client.isFetchingCount, 1);

      client.updateInfiniteQueryState<int, int>(
        ['inf'],
        InfiniteSuccess(
          data: InfiniteData(pages: const [1], pageParams: const [0]),
          hasNextPage: false,
          hasPreviousPage: false,
          updatedAt: DateTime(2026),
        ),
      );
      await pumpEventQueue();

      expect(client.isFetchingCount, 0);
      expect(counts, [1, 0]);
    });
  });
}
