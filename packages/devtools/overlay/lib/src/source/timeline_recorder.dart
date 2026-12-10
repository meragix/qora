import 'dart:async';
import 'dart:collection';

import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/model/mutation_view.dart';
import 'package:qora_devtools_overlay/src/model/timeline_event.dart';

/// The overlay's [QoraTracker]: records the timeline and the mutations, so
/// both have a history when the panel opens.
///
/// It does not mirror query state; the Queries tab reads the cache itself.
/// It asks for no serialization ([needsSerialization] is `false`): payloads
/// stay live objects and are converted only when the panel shows them.
///
/// The timeline keeps the last [maxEvents] events. Mutations are kept per
/// mutation id, which is the id of a mutation controller, reused by each of
/// its calls: the last [maxEvents] controllers, each with its latest call.
class TimelineRecorder implements QoraTracker {
  /// Creates a recorder keeping the last [maxEvents] events and mutations.
  TimelineRecorder({this.maxEvents = 200});

  /// How many timeline events, and how many mutations, are kept.
  final int maxEvents;

  final _mutationController = StreamController<MutationView>.broadcast();
  final _timelineController = StreamController<TimelineEvent>.broadcast();

  // Latest call by mutation id, oldest first. A call keeps its place when
  // it settles; a new call of the same id moves to the end.
  final _mutations = <String, MutationView>{};

  // Calls started and not settled, outside the [maxEvents] cap: a call
  // pushed out of [_mutations] still settles with its key and duration.
  final _running = <String, MutationView>{};
  late final _timelineHistory = ListQueue<TimelineEvent>(maxEvents);

  // Start times (ms since epoch) of running fetches, for the durations
  // shown in the timeline.
  final _fetchStartMs = <String, int>{};

  // Keys seen at least once, to tell a first fetch from a refetch.
  final _seenKeys = <String>{};

  bool _disposed = false;

  /// Every mutation call as it starts and as it settles.
  Stream<MutationView> get onMutation => _mutationController.stream;

  /// Every timeline event as it is recorded.
  Stream<TimelineEvent> get onTimeline => _timelineController.stream;

  /// The recorded mutation calls, oldest first.
  List<MutationView> get mutations => List.unmodifiable(_mutations.values);

  /// The recorded call with [id], or `null` once it left the history.
  MutationView? mutation(String id) => _mutations[id];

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
    final call = MutationView(
      id: id,
      key: key,
      variables: variables,
      startedAt: DateTime.now(),
    );
    _running[id] = call;
    _put(call, isNew: true);
    _emitTimeline(TimelineEventType.mutationStarted, key, id: id);
  }

  @override
  void onMutationSettled(String id, bool success, Object? result) {
    if (_disposed) return;
    final now = DateTime.now();
    final started = _running.remove(id);
    // Without a recorded start, this settle is a call of its own: one that
    // started before the recorder was attached, failed in onMutate, or
    // showed an optimistic result offline. Its start, variables and
    // duration are unknown; the key is the one its controller used last.
    final call = (started ??
            MutationView(
              id: id,
              key: _mutations[id]?.key ?? '',
              startedAt: now,
              startSeen: false,
            ))
        .settle(success: success, result: result, at: now);
    _put(call, isNew: started == null);
    _emitTimeline(
      success
          ? TimelineEventType.mutationSuccess
          : TimelineEventType.mutationError,
      call.key.isEmpty ? null : call.key,
      id: id,
      duration: started == null ? null : call.elapsed!.inMilliseconds,
    );
  }

  /// Stores [call] as the latest of its id: in place when it updates the
  /// shown call, at the end when [isNew] or when the id left the history.
  void _put(MutationView call, {required bool isNew}) {
    if (isNew) _mutations.remove(call.id);
    if (!_mutations.containsKey(call.id) && _mutations.length >= maxEvents) {
      // The oldest settled call goes first, so a running one stays shown.
      final settled = _mutations.values.where((m) => m.settledAt != null);
      _mutations.remove(
        settled.isEmpty ? _mutations.keys.first : settled.first.id,
      );
    }
    _mutations[call.id] = call;
    _mutationController.add(call);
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
    _mutations.clear();
    _running.clear();
    _timelineHistory.clear();
    _fetchStartMs.clear();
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
