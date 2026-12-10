import 'dart:async';
import 'dart:collection';

import 'package:qora/qora.dart';
import 'package:qora_devtools_shared/qora_devtools_shared.dart';

/// The overlay's [QoraTracker]: records the timeline and the mutations, so
/// both have a history when the panel opens.
///
/// It does not mirror query state; the Queries tab reads the cache itself.
/// It asks for no serialization ([needsSerialization] is `false`): payloads
/// stay live objects and are converted only when the panel shows them.
///
/// Each history keeps the last [maxEvents] entries.
class TimelineRecorder implements QoraTracker {
  /// Creates a recorder keeping the last [maxEvents] entries per history.
  TimelineRecorder({this.maxEvents = 200});

  /// How many timeline events and mutation events are kept.
  final int maxEvents;

  final _mutationController = StreamController<MutationEvent>.broadcast();
  final _timelineController = StreamController<TimelineEvent>.broadcast();

  late final _mutationHistory = ListQueue<MutationEvent>(maxEvents);
  late final _timelineHistory = ListQueue<TimelineEvent>(maxEvents);

  // Mutation id to key: the settled hook does not carry the key.
  final _mutationKeys = <String, String>{};

  // Start times (ms since epoch) of running fetches and mutations, for the
  // durations shown in the timeline.
  final _fetchStartMs = <String, int>{};
  final _mutationStartMs = <String, int>{};

  // Keys seen at least once, to tell a first fetch from a refetch.
  final _seenKeys = <String>{};

  bool _disposed = false;

  /// Every mutation event as it is recorded.
  Stream<MutationEvent> get onMutation => _mutationController.stream;

  /// Every timeline event as it is recorded.
  Stream<TimelineEvent> get onTimeline => _timelineController.stream;

  /// The recorded mutation events, oldest first.
  List<MutationEvent> get mutationHistory =>
      List.unmodifiable(_mutationHistory);

  /// The recorded timeline events, oldest first.
  List<TimelineEvent> get timelineHistory =>
      List.unmodifiable(_timelineHistory);

  @override
  bool get needsSerialization => false;

  @override
  void onQueryFetching(String key) {
    if (_disposed) return;
    _fetchStartMs[key] = DateTime.now().millisecondsSinceEpoch;
    _emitTimeline(
      _seenKeys.add(key)
          ? TimelineEventType.queryCreated
          : TimelineEventType.fetchStarted,
      key,
    );
  }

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
  }) {
    if (_disposed) return;
    final startMs = _fetchStartMs.remove(key);
    _emitTimeline(
      status?.toString() == 'error'
          ? TimelineEventType.fetchError
          : TimelineEventType.fetchSuccess,
      key,
      duration: startMs == null
          ? null
          : DateTime.now().millisecondsSinceEpoch - startMs,
    );
  }

  @override
  void onQueryCancelled(String key) {
    if (_disposed) return;
    _fetchStartMs.remove(key);
    _emitTimeline(TimelineEventType.queryCancelled, key);
  }

  @override
  void onQueryInvalidated(String key) {
    if (_disposed) return;
    _emitTimeline(TimelineEventType.queryInvalidated, key);
  }

  @override
  void onQueryRemoved(String key) {
    if (_disposed) return;
    _seenKeys.remove(key);
    _fetchStartMs.remove(key);
    _emitTimeline(TimelineEventType.queryRemoved, key);
  }

  @override
  void onQueryMarkedStale(String key) {
    if (_disposed) return;
    _emitTimeline(TimelineEventType.queryMarkedStale, key);
  }

  /// Called by `setQueryData`: a cache write, optimistic or not.
  @override
  void onOptimisticUpdate(String key, Object? optimisticData) {
    if (_disposed) return;
    _emitTimeline(TimelineEventType.optimisticUpdate, key);
  }

  @override
  void onMutationStarted(String id, String key, Object? variables) {
    if (_disposed) return;
    _mutationKeys[id] = key;
    _mutationStartMs[id] = DateTime.now().millisecondsSinceEpoch;
    _push(
      _mutationHistory,
      _mutationController,
      MutationEvent.started(id: id, key: key, variables: variables),
    );
    _emitTimeline(TimelineEventType.mutationStarted, key, id: id);
  }

  @override
  void onMutationSettled(String id, bool success, Object? result) {
    if (_disposed) return;
    final key = _mutationKeys.remove(id) ?? '';
    final startMs = _mutationStartMs.remove(id);
    _push(
      _mutationHistory,
      _mutationController,
      MutationEvent.settled(id: id, key: key, success: success, result: result),
    );
    _emitTimeline(
      success
          ? TimelineEventType.mutationSuccess
          : TimelineEventType.mutationError,
      key.isEmpty ? null : key,
      id: id,
      duration: startMs == null
          ? null
          : DateTime.now().millisecondsSinceEpoch - startMs,
    );
  }

  @override
  void onCacheCleared() {
    if (_disposed) return;
    _seenKeys.clear();
    _fetchStartMs.clear();
    _emitTimeline(TimelineEventType.cacheCleared, null);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _mutationController.close();
    _timelineController.close();
    _mutationHistory.clear();
    _timelineHistory.clear();
    _mutationKeys.clear();
    _fetchStartMs.clear();
    _mutationStartMs.clear();
    _seenKeys.clear();
  }

  /// Whether [dispose] was called.
  bool get isDisposed => _disposed;

  void _emitTimeline(
    TimelineEventType type,
    String? key, {
    String? id,
    int? duration,
  }) {
    _push(
      _timelineHistory,
      _timelineController,
      TimelineEvent(
        type: type,
        key: key,
        mutationId: id,
        timestamp: DateTime.now(),
        duration: duration,
      ),
    );
  }

  void _push<T>(ListQueue<T> buffer, StreamController<T> stream, T event) {
    if (buffer.length >= maxEvents) buffer.removeFirst();
    buffer.addLast(event);
    stream.add(event);
  }
}
