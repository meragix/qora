import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_controller.dart';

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

class _UserId {
  const _UserId(this.value);
  final int value;
  Map<String, Object?> toJson() => {'id': value};
}

class _When {
  const _When(this.at);
  final DateTime at;
  // Not encodable: jsonEncode throws on the DateTime.
  Object toJson() => at;
}

enum _Kind { a }

QueryDebugSnapshot _snap({required bool isStale}) => QueryDebugSnapshot(
      key: const ['a'],
      state: const Initial<Object?>(),
      fetchStatus: FetchStatus.idle,
      observerCount: 0,
      isStale: isStale,
      createdAt: DateTime(2026),
      lastAccessedAt: DateTime(2026),
      gcTime: const Duration(minutes: 5),
    );

void main() {
  late QoraClient client;
  late QueriesController controller;
  late int notifications;

  setUp(() {
    client = QoraClient(
      config: const QoraClientConfig(
        defaultOptions: QoraOptions(retryCount: 0),
      ),
    );
    controller = QueriesController(client, schedule: scheduleMicrotask)
      ..addListener(() => notifications++);
    notifications = 0;
  });

  tearDown(() {
    controller.dispose();
    client.dispose();
  });

  QueryView row(List<Object> key, {bool infinite = false}) =>
      controller.queries.singleWhere(
        (q) => q.id == QueryId(QueryView.encodeKey(key), isInfinite: infinite),
      );

  test('a failed fetch shows an error row, not fetching', () async {
    await expectLater(
      client.fetchQuery<int>(
        key: ['todos'],
        fetcher: () async => throw StateError('boom'),
      ),
      throwsStateError,
    );
    await pumpEventQueue();

    expect(row(['todos']).status, QueryStatus.error);
    expect(controller.fetchingCount, 0);
  });

  test('a running fetch shows fetching, then the result', () async {
    final gate = Completer<int>();
    final future =
        client.fetchQuery<int>(key: ['n'], fetcher: () => gate.future);
    await pumpEventQueue();
    expect(row(['n']).status, QueryStatus.fetching);
    expect(controller.fetchingCount, 1);

    gate.complete(1);
    await future;
    await pumpEventQueue();

    expect(row(['n']).snapshot.state.dataOrNull, 1);
    expect(controller.fetchingCount, 0);
  });

  test('a cancelled fetch does not stay fetching', () async {
    await client.fetchQuery<int>(key: ['n'], fetcher: () async => 1);
    final token = CancelToken();
    client.invalidate(['n']);
    final future = client.fetchQuery<int>(
      key: ['n'],
      fetcher: () async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        return 2;
      },
      cancelToken: token,
    );
    token.cancel();
    await expectLater(future, throwsA(isA<QoraCancelException>()));
    await pumpEventQueue();

    expect(row(['n']).status, isNot(QueryStatus.fetching));
  });

  test('setQueryData, hydration and initialData each create a row', () async {
    client.setQueryData<String>(['set'], 'a');
    client.hydrateQuery<String>(['hydrated'], 'b');
    client.prepopulateCache<String>(
      ['seeded'],
      const QoraOptions(initialData: 'c'),
    );
    await pumpEventQueue();

    expect(row(['set']).snapshot.state.dataOrNull, 'a');
    expect(row(['hydrated']).snapshot.state.dataOrNull, 'b');
    expect(row(['seeded']).snapshot.state.dataOrNull, 'c');
  });

  test('a query waiting for the network shows paused', () async {
    final network = _FakeConnectivity();
    client.attachConnectivityManager(network);
    network.set(NetworkStatus.offline);
    await pumpEventQueue();

    final paused = client.fetchQuery<int>(key: ['p'], fetcher: () async => 1);
    unawaited(paused.catchError((Object _) => 0));
    await pumpEventQueue();

    expect(row(['p']).status, QueryStatus.paused);
  });

  test('an unobserved query is inactive, an observed one is not', () async {
    final watch = client
        .watchQuery<int>(key: ['w'], fetcher: () async => 1).listen((_) {});
    await pumpEventQueue();
    expect(row(['w']).status, QueryStatus.stale);
    expect(row(['w']).snapshot.observerCount, 1);

    await watch.cancel();
    await pumpEventQueue();

    expect(row(['w']).status, QueryStatus.inactive);
  });

  test('removeQuery and clear remove rows', () async {
    client.setQueryData<int>(['a'], 1);
    client.setQueryData<int>(['b'], 2);
    await pumpEventQueue();

    client.removeQuery(['a']);
    await pumpEventQueue();
    expect(controller.queries.map((q) => q.label), ['b']);

    client.clear();
    await pumpEventQueue();
    expect(controller.queries, isEmpty);
  });

  test('a burst of changes notifies once', () async {
    for (var i = 0; i < 50; i++) {
      client.setQueryData<int>(['k', i], i);
    }
    await pumpEventQueue();

    expect(controller.queries, hasLength(50));
    expect(notifications, 1);
  });

  test('a change no row shows does not notify', () async {
    client.setQueryData<int>(['a'], 1);
    await pumpEventQueue();
    notifications = 0;

    controller.refreshNow();

    expect(notifications, 0);
  });

  test('the selection survives a refetch and is empty while removed', () async {
    client.setQueryData<int>(['a'], 1);
    await pumpEventQueue();
    controller.select(row(['a']).id);

    client.setQueryData<int>(['a'], 2);
    await pumpEventQueue();
    expect(controller.selected?.snapshot.state.dataOrNull, 2);

    client.removeQuery(['a']);
    await pumpEventQueue();
    expect(controller.selected, isNull);
  });

  Future<void> selectA() async {
    client.setQueryData<int>(['a'], 1);
    await pumpEventQueue();
    controller.select(row(['a']).id);
  }

  test('trigger loading, then restore, puts the query back exactly', () async {
    await selectA();
    final before = client.debugQuerySnapshot(['a'])!.state;

    controller.triggerLoading();
    await pumpEventQueue();
    expect(client.getQueryState<int>(['a']), isA<Loading<int>>());
    expect(controller.canRestoreSelected, isTrue);

    controller.restore();
    await pumpEventQueue();
    expect(client.debugQuerySnapshot(['a'])!.state, before);
    expect(controller.canRestoreSelected, isFalse);
  });

  test('trigger error keeps the data; restore skips chained triggers',
      () async {
    await selectA();
    final before = client.debugQuerySnapshot(['a'])!.state;

    controller.triggerError();
    await pumpEventQueue();
    final failure = client.getQueryState<int>(['a']);
    expect(failure, isA<Failure<int>>());
    expect((failure as Failure<int>).previousData, 1);

    controller.triggerLoading();
    await pumpEventQueue();
    controller.restore();
    await pumpEventQueue();
    expect(client.debugQuerySnapshot(['a'])!.state, before);
  });

  test('a real change drops the restore point', () async {
    await selectA();
    controller.triggerError();
    await pumpEventQueue();

    client.setQueryData<int>(['a'], 2);
    await pumpEventQueue();
    expect(controller.canRestoreSelected, isFalse);
    expect(controller.actionNotice, contains('changed since the trigger'));

    controller.restore();
    expect(client.getQueryData<int>(['a']), 2);
  });

  test('a write in the same frame as restore wins', () async {
    await selectA();
    controller.triggerError();
    await pumpEventQueue();

    // No frame between the write and the tap: the restore point is still
    // there, but it no longer matches the live state.
    client.setQueryData<int>(['a'], 2);
    controller.restore();
    expect(client.getQueryData<int>(['a']), 2);
    expect(controller.actionNotice, contains('nothing to restore'));

    controller.invalidate();
    expect(controller.actionNotice, isNull);
  });

  test('a trigger after a same-frame write saves the new state', () async {
    await selectA();
    controller.triggerError();
    await pumpEventQueue();

    client.setQueryData<int>(['a'], 3);
    final fresh = client.debugQuerySnapshot(['a'])!.state;
    controller.triggerLoading();
    controller.restore();
    expect(client.debugQuerySnapshot(['a'])!.state, fresh);
  });

  test('reset refetches an observed query', () async {
    var calls = 0;
    final sub = client.watchQuery<int>(
        key: ['a'], fetcher: () async => ++calls).listen((_) {});
    addTearDown(sub.cancel);
    await pumpEventQueue();
    controller.select(row(['a']).id);
    expect(calls, 1);

    controller.reset();
    await pumpEventQueue();
    expect(calls, 2);
    expect(client.getQueryData<int>(['a']), 2);
  });

  test('reset during a fetch does not start a second one', () async {
    var calls = 0;
    final pending = Completer<int>();
    final sub = client.watchQuery<int>(
      key: ['a'],
      fetcher: () {
        calls++;
        return pending.future;
      },
    ).listen((_) {});
    addTearDown(sub.cancel);
    await pumpEventQueue();
    controller.select(row(['a']).id);

    controller.reset();
    await pumpEventQueue();
    expect(calls, 1);

    pending.complete(7);
    await pumpEventQueue();
    expect(client.getQueryData<int>(['a']), 7);
  });

  test('editing a path that is gone says so', () async {
    client.setQueryData<Map<String, dynamic>>([
      'a'
    ], {
      'items': <dynamic>[1]
    });
    await pumpEventQueue();
    controller.select(row(['a']).id);

    expect(
      controller.editSelectedData(['items', 3], 2),
      contains('no longer exists'),
    );
  });

  test('an error keeping data can be edited', () async {
    client.setQueryData<Map<String, dynamic>>(['a'], {'n': 1});
    await pumpEventQueue();
    controller.select(row(['a']).id);
    controller.triggerError();

    expect(controller.editSelectedData(['n'], 2), isNull);
    expect(client.getQueryData<Map<String, dynamic>>(['a']), {'n': 2});
  });

  test('reset and remove act on the selected query', () async {
    await selectA();

    controller.reset();
    expect(client.getQueryState<int>(['a']), isA<Initial<int>>());

    controller.remove();
    expect(client.debugQuerySnapshot(['a']), isNull);
  });

  test('an infinite query gets a row with invalidate only', () async {
    client.updateInfiniteQueryState<int, int>(
      ['feed'],
      const InfiniteLoading(),
    );
    await pumpEventQueue();
    final feed = row(['feed'], infinite: true);
    controller.select(feed.id);

    expect(feed.status, QueryStatus.fetching);
    expect(controller.canEditSelected, isFalse);
    controller.remove();
    expect(client.debugQuerySnapshot(['feed'], infinite: true), isNotNull);
  });

  test('keys with custom objects get distinct rows and labels', () async {
    client
      ..setQueryData<int>(const ['user', _UserId(1)], 1)
      ..setQueryData<int>(const ['user', _UserId(2)], 2);
    await pumpEventQueue();

    final ids = controller.queries.map((q) => q.id).toSet();
    final labels = controller.queries.map((q) => q.label).toSet();
    expect(ids, hasLength(2));
    expect(labels, hasLength(2));
    expect(labels, contains(contains('"id":1')));
  });

  test('an inactive query going stale counts as a change', () {
    final fresh = QueryView.from(_snap(isStale: false));
    final stale = QueryView.from(_snap(isStale: true));

    expect(fresh.status, stale.status);
    expect(fresh.sameAs(stale), isFalse);
  });

  test('a key part jsonEncode rejects still gets a row', () async {
    final sub = client.watchInfiniteState<int, int>(
        ['x', _When(DateTime(2026))]).listen((_) {});
    addTearDown(sub.cancel);
    await pumpEventQueue();

    expect(controller.queries, hasLength(1));
  });

  test('labels show enums and dates without quotes', () {
    expect(
      QueryView.formatKey(['a', _Kind.a, DateTime(2026)]),
      'a  ›  _Kind.a  ›  2026-01-01 00:00:00.000',
    );
  });
}
