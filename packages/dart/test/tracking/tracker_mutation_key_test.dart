import 'package:qora/qora.dart';
import 'package:test/test.dart';

/// Records the key each started mutation is reported under.
class _RecordingTracker implements QoraTracker {
  final List<String> startedKeys = [];

  @override
  bool get needsSerialization => false;

  @override
  void onMutationStarted(String id, String key, Object? variables) =>
      startedKeys.add(key);

  @override
  void onQueryFetching(String key) {}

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
  }) {}

  @override
  void onQueryCancelled(String key) {}

  @override
  void onQueryInvalidated(String key) {}

  @override
  void onQueryRemoved(String key) {}

  @override
  void onQueryMarkedStale(String key) {}

  @override
  void onMutationSettled(String id, bool success, Object? result) {}

  @override
  void onOptimisticUpdate(String key, Object? optimisticData) {}

  @override
  void onCacheCleared() {}

  @override
  void dispose() {}
}

void main() {
  late _RecordingTracker tracker;
  late QoraClient client;

  setUp(() {
    tracker = _RecordingTracker();
    client = QoraClient(tracker: tracker);
    client.registerMutation<int, int>(
      'todos.create',
      mutator: (v, _) async => v,
      variables:
          QoraSerializer<int>(toJson: (v) => v, fromJson: (j) => j as int),
    );
  });

  tearDown(() => client.dispose());

  MutationController<int, int, void> controller({
    Map<String, Object?>? metadata,
  }) =>
      MutationController<int, int, void>(
        options: const MutationOptions(mutationKey: 'todos.create'),
        registry: client.mutationRegistry,
        tracker: client,
        metadata: metadata,
      );

  test('a registered mutation is reported under its mutationKey', () async {
    await controller().mutate(1);

    expect(tracker.startedKeys, ['todos.create']);
  });

  test('metadata queryKey still wins over the mutationKey', () async {
    await controller(metadata: {'queryKey': 'todos'}).mutate(1);

    expect(tracker.startedKeys, ['todos']);
  });

  test('the caller metadata reaches mutationEvents with the key added',
      () async {
    final events = <MutationUpdate>[];
    final sub = client.mutationEvents.listen(events.add);

    await controller(metadata: {'screen': 'list'}).mutate(1);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    expect(
      events.first.metadata,
      {'screen': 'list', 'mutationKey': 'todos.create'},
    );
  });
}
