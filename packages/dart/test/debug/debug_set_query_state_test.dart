import 'dart:async';

import 'package:qora/qora.dart';
import 'package:test/test.dart';

const _stringSerializer = QoraSerializer<String>(
  toJson: _identity,
  fromJson: _fromJson,
);

dynamic _identity(String value) => value;
String _fromJson(dynamic json) => json as String;

void main() {
  late QoraClient client;

  setUp(() => client = QoraClient());
  tearDown(() => client.dispose());

  QoraState<Object?> stateOf(Object key) =>
      client.debugQuerySnapshot(key)!.state;

  test('rebuilds each state with the type of the query', () {
    client.setQueryData<int>(['n'], 1);

    client.debugSetQueryState(['n'], const Loading<Object?>(previousData: 1));
    expect(stateOf(['n']), isA<Loading<int>>());

    client.debugSetQueryState(
      ['n'],
      Failure<Object?>(error: 'boom', previousData: 1),
    );
    expect(stateOf(['n']), isA<Failure<int>>());
    expect((stateOf(['n']) as Failure).previousData, 1);

    client.debugSetQueryState(['n'], const Initial<Object?>());
    expect(stateOf(['n']), isA<Initial<int>>());
  });

  test('a snapshot state restores the query exactly', () {
    client.setQueryData<int>(['n'], 1);
    final before = stateOf(['n']);

    client.debugSetQueryState(['n'], Failure<Object?>(error: 'boom'));
    client.debugSetQueryState(['n'], before);

    expect(stateOf(['n']), before);
  });

  test('keeps a pending revalidation from markStale', () async {
    await client.fetchQuery<int>(
      key: ['n'],
      fetcher: () async => 1,
      options: const QoraOptions(staleTime: Duration(minutes: 5)),
    );
    client.markStale(['n']);
    final before = stateOf(['n']);

    client.debugSetQueryState(['n'], Failure<Object?>(error: 'boom'));
    client.debugSetQueryState(['n'], before);

    expect(client.debugQuerySnapshot(['n'])!.isStale, isTrue);
  });

  test('data of another type throws and leaves the state alone', () {
    client.setQueryData<int>(['n'], 1);
    final before = stateOf(['n']);

    expect(
      () => client.debugSetQueryState(
        ['n'],
        Success<Object?>(data: 'one', updatedAt: DateTime(2026)),
      ),
      throwsArgumentError,
    );
    expect(
      () => client.debugSetQueryState(
        ['n'],
        const Loading<Object?>(previousData: 'one'),
      ),
      throwsArgumentError,
    );
    expect(stateOf(['n']), before);
  });

  test('an unknown or infinite key is a no-op', () {
    client
        .updateInfiniteQueryState<int, int>(['feed'], const InfiniteLoading());

    client.debugSetQueryState(['nope'], const Initial<Object?>());
    client.debugSetQueryState(['feed'], const Initial<Object?>());

    expect(client.debugQuerySnapshot(['nope']), isNull);
    expect(
      client.debugQuerySnapshot(['feed'], infinite: true)!.state,
      isA<Loading<Object?>>(),
    );
  });

  test('emits an updated cache event', () async {
    client.setQueryData<int>(['n'], 1);
    final events = <QueryCacheEventType>[];
    final sub = client.debugCacheEvents.listen((e) => events.add(e.type));
    addTearDown(sub.cancel);

    client.debugSetQueryState(['n'], const Initial<Object?>());
    await pumpEventQueue();

    expect(events, [QueryCacheEventType.updated]);
  });

  test('observers see the state and no fetch starts', () async {
    var fetches = 0;
    final states = <QoraState<int>>[];
    final stream = client.watchQuery<int>(
      key: ['n'],
      fetcher: () async => ++fetches,
    );
    final sub = stream.listen(states.add);
    addTearDown(sub.cancel);
    await pumpEventQueue();
    expect(fetches, 1);

    client.debugSetQueryState(['n'], const Loading<Object?>(previousData: 1));
    await pumpEventQueue();

    expect(states.last, isA<Loading<int>>());
    expect(fetches, 1);
  });

  test('a fetch that completes later replaces the debug state', () async {
    final gate = Completer<int>();
    final future =
        client.fetchQuery<int>(key: ['n'], fetcher: () => gate.future);
    await pumpEventQueue();

    client.debugSetQueryState(['n'], Failure<Object?>(error: 'boom'));
    gate.complete(7);
    await future;

    expect(stateOf(['n']), isA<Success<int>>());
  });

  test('a debug state is never persisted', () async {
    final storage = InMemoryStorageAdapter();
    final persisted = PersistQoraClient(storage: storage)
      ..registerSerializer<String>(_stringSerializer, name: 'String');
    addTearDown(persisted.dispose);
    await persisted.fetchQuery<String>(key: ['s'], fetcher: () async => 'real');
    await pumpEventQueue();

    Future<Map<String, String?>> dump() async => {
          for (final k in await storage.keys()) k: await storage.read(k),
        };
    final before = await dump();
    expect(before, isNotEmpty);

    persisted.debugSetQueryState(
      ['s'],
      Success<Object?>(data: 'fake', updatedAt: DateTime(2026)),
    );
    await pumpEventQueue();

    expect(await dump(), before);
  });
}
