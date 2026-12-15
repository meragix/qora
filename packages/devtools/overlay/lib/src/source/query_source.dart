import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/model/data_edit.dart';
import 'package:qora_devtools_overlay/src/model/query_options_view.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';

/// The cache of a [QoraClient], as overlay rows, and the debug actions on
/// it.
///
/// The only place the Queries feature touches the core: it reads
/// [QoraClient.debugQuerySnapshots] into [QueryView]s and writes through
/// the client's debug methods. Trigger restore points live here because
/// they hold core states, compared by identity.
class QuerySource {
  /// Reads and writes the cache of [client].
  QuerySource(this._client);

  final QoraClient _client;

  // Formatted labels by row id, so a refresh does not format every key
  // again.
  final _labels = <QueryId, String>{};

  // State to restore per query, and the state the trigger applied: when the
  // query moves on from the applied state (a fetch, setQueryData), the
  // restore point is stale and is dropped.
  final _restorePoints =
      <QueryId, ({QoraState<Object?> saved, QoraState<Object?> applied})>{};

  /// Emits on every cache change.
  Stream<Object?> get changes => _client.debugCacheEvents;

  /// The client defaults the Options tab compares a query with.
  QueryOptionsView get defaults =>
      queryOptionsViewOf(_client.config.defaultOptions);

  /// One row per cached query, newest first, and the ids whose restore
  /// point this read dropped because the query changed since the trigger.
  ({List<QueryView> rows, Set<QueryId> lostRestorePoints}) read() {
    final snapshots = _client.debugQuerySnapshots();
    final seen = <QueryId>{};
    final views = <QueryView>[];
    final states = <QueryId, QoraState<Object?>>{};
    for (final s in snapshots) {
      final id = QueryId(QueryView.encodeKey(s.key), isInfinite: s.isInfinite);
      seen.add(id);
      states[id] = s.state;
      final label = _labels.putIfAbsent(id, () => QueryView.formatKey(s.key));
      views.add(queryViewOf(s, id: id, label: label));
    }
    _labels.removeWhere((id, _) => !seen.contains(id));
    views.sort((a, b) {
      final byAge = b.createdAt.compareTo(a.createdAt);
      return byAge != 0 ? byAge : a.id.toString().compareTo(b.id.toString());
    });

    final lost = <QueryId>{};
    _restorePoints.removeWhere((id, point) {
      final stale = !identical(states[id], point.applied);
      // A query that left the cache loses its point without a notice.
      if (stale && states.containsKey(id)) lost.add(id);
      return stale;
    });
    return (rows: List.unmodifiable(views), lostRestorePoints: lost);
  }

  /// Observed, the query refetches; unobserved, it is only marked stale.
  void invalidate(QueryView q) => q.isInfinite
      ? _client.invalidateInfiniteQuery(q.key)
      : _client.invalidate(q.key);

  /// Puts [q] back in `Initial`. A query watched by a fetching `watchQuery`
  /// then refetches through an invalidation, which trackers see; an
  /// observe-only or disabled watcher stays on `Initial`. A fetch already
  /// running is left to land instead of being doubled.
  void reset(QueryView q) {
    _restorePoints.remove(q.id);
    final fetching =
        _client.debugQuerySnapshot(q.key)?.fetchStatus == FetchStatus.fetching;
    _client.debugSetQueryState(q.key, const Initial<Object?>());
    if (!fetching && _client.hasActiveWatcher(q.key)) {
      _client.invalidate(q.key);
    }
  }

  /// Removes [q] from the cache.
  void remove(QueryView q) => _client.removeQuery(q.key);

  /// Shows [q] as loading, keeping its data, until [restore].
  void triggerLoading(QueryView q) =>
      _trigger(q, (data) => Loading<Object?>(previousData: data));

  /// Puts [q] in `Failure`, keeping its data, until [restore].
  void triggerError(QueryView q) => _trigger(
        q,
        (data) => Failure<Object?>(
          error: Exception('Triggered from Qora DevTools'),
          previousData: data,
        ),
      );

  /// Whether the query with [id] is in a triggered state [restore] can
  /// undo.
  bool canRestore(QueryId? id) => _restorePoints.containsKey(id);

  /// Puts [q] back in the state it had before the first trigger. Returns
  /// `false`, and drops the restore point, when the query changed since
  /// the trigger: restoring would bring old data back.
  bool restore(QueryView q) {
    final point = _restorePoints.remove(q.id);
    if (point == null) return false;
    // Rows refresh once per frame: a write may have landed since.
    if (!identical(_client.debugQuerySnapshot(q.key)?.state, point.applied)) {
      return false;
    }
    _client.debugSetQueryState(q.key, point.saved);
    return true;
  }

  /// Writes [value] at [path] (map keys and list indexes) in the data of
  /// [q], as a `Success` updated now. Unlike `setQueryData`, a pending
  /// `markStale` is kept, so the next mount still refetches.
  ///
  /// Returns why the edit was refused, or `null` once applied. Only JSON
  /// data is editable, and the result must still match the query's type.
  String? editData(QueryView q, List<Object> path, Object? value) {
    if (q.isInfinite) return 'Infinite queries cannot be edited.';
    final live = _client.debugQuerySnapshot(q.key);
    if (live == null) return 'This query was removed from the cache.';
    final data = live.state.dataOrNull;
    if (!isJsonNative(data)) {
      return 'Only JSON data (maps, lists, primitives) can be edited.';
    }
    final Object? next;
    try {
      next = replaceAt(data, path, value);
    } on ArgumentError {
      // A fetch or an edit changed the shape since the field was opened.
      return 'This value no longer exists; reopen the field.';
    } on TypeError {
      return 'The value does not match the type of this list.';
    }
    try {
      _client.debugSetQueryState(
        q.key,
        Success<Object?>(data: next, updatedAt: DateTime.now()),
      );
    } on ArgumentError {
      // Maps are rebuilt as Map<String, dynamic>, which a query typed with
      // a narrower map (Map<String, int>) refuses.
      return "The query's type does not accept the edited data. Typed "
          'collections such as Map<String, int> cannot be edited.';
    }
    _restorePoints.remove(q.id);
    return null;
  }

  void _trigger(QueryView q, QoraState<Object?> Function(Object? data) build) {
    // The row may be a frame old; act on the live state.
    final live = _client.debugQuerySnapshot(q.key)?.state;
    if (live == null) return;
    // Chained triggers keep the first saved state, so Restore goes back to
    // the real one.
    final point = _restorePoints[q.id];
    final saved =
        point != null && identical(live, point.applied) ? point.saved : live;
    _client.debugSetQueryState(q.key, build(live.dataOrNull));
    final applied = _client.debugQuerySnapshot(q.key)!.state;
    _restorePoints[q.id] = (saved: saved, applied: applied);
  }
}

/// The row for [snapshot]. [id] and [label] are computed from the key when
/// not given.
QueryView queryViewOf(
  QueryDebugSnapshot snapshot, {
  QueryId? id,
  String? label,
}) {
  final state = snapshot.state;
  final options = snapshot.options;
  return QueryView(
    id: id ??
        QueryId(
          QueryView.encodeKey(snapshot.key),
          isInfinite: snapshot.isInfinite,
        ),
    label: label ?? QueryView.formatKey(snapshot.key),
    key: snapshot.key,
    status: queryStatusOf(snapshot),
    phase: switch (state) {
      Initial() => QueryPhase.initial,
      Loading() => QueryPhase.loading,
      Success() => QueryPhase.success,
      Failure() => QueryPhase.failure,
    },
    data: state.dataOrNull,
    error: state.errorOrNull,
    dataUpdatedAt: switch (state) {
      Success(:final updatedAt) => updatedAt,
      _ => null,
    },
    observerCount: snapshot.observerCount,
    isStale: snapshot.isStale,
    createdAt: snapshot.createdAt,
    gcTime: snapshot.gcTime,
    gcAt: snapshot.gcAt,
    options: options == null ? null : queryOptionsViewOf(options),
  );
}

/// The status of [snapshot]: a running fetch hides everything else, then a
/// paused one, then an error, then an unobserved query, then stale or fresh
/// data.
QueryStatus queryStatusOf(QueryDebugSnapshot snapshot) {
  if (snapshot.fetchStatus == FetchStatus.fetching) return QueryStatus.fetching;
  if (snapshot.fetchStatus == FetchStatus.paused) return QueryStatus.paused;
  if (snapshot.state is Failure) return QueryStatus.error;
  if (snapshot.observerCount == 0) return QueryStatus.inactive;
  if (snapshot.isStale) return QueryStatus.stale;
  return QueryStatus.fresh;
}

/// The Options tab view of [o].
QueryOptionsView queryOptionsViewOf(QoraOptions o) => QueryOptionsView(
      staleTime: o.staleTime,
      gcTime: o.gcTime,
      retryCount: o.retryCount,
      retryDelay: o.retryDelay,
      networkMode: o.networkMode.name,
      refetchOnWindowFocus: o.refetchOnWindowFocus,
      refetchOnReconnect: o.refetchOnReconnect,
      refetchInterval: o.refetchInterval,
      keepPreviousData: o.keepPreviousData,
      structuralSharing: o.structuralSharing,
      enabled: o.enabled,
      tags: [for (final t in o.providesTags ?? const <QueryTag>[]) '$t'],
      toJson: o.toJson,
    );
