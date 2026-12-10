import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/model/data_edit.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';

/// Runs a callback before the next frame.
typedef FrameScheduler = void Function(VoidCallback callback);

void _nextFrame(VoidCallback callback) =>
    SchedulerBinding.instance.scheduleFrameCallback((_) => callback());

/// The Queries tab state, read from the cache of [client].
///
/// Reads [QoraClient.debugQuerySnapshots] and refreshes on
/// [QoraClient.debugCacheEvents], at most once per frame: a refetch of 50
/// queries costs one rebuild. A one-second tick also refreshes, because
/// data turns stale with time and no event says so. Listeners are notified
/// only when a row would render differently.
///
/// Created when the panel opens and disposed when it closes, so a closed
/// panel costs nothing.
class QueriesController extends ChangeNotifier {
  /// Watches the cache of [client].
  ///
  /// [schedule] defers a refresh to the next frame; tests pass a microtask
  /// scheduler. [tick] is the period of the time-based refresh.
  QueriesController(
    this.client, {
    FrameScheduler schedule = _nextFrame,
    Duration tick = const Duration(seconds: 1),
  }) : _schedule = schedule {
    _queries = _read();
    _events = client.debugCacheEvents.listen((_) => _markDirty());
    _ticker = Timer.periodic(tick, (_) => _markDirty());
  }

  /// The client whose cache is shown.
  final QoraClient client;

  final FrameScheduler _schedule;
  late final StreamSubscription<QueryCacheEvent> _events;
  late final Timer _ticker;

  List<QueryView> _queries = const [];
  QueryId? _selectedId;
  bool _dirty = false;
  bool _disposed = false;

  // Formatted labels and ids by encoded key, so a refresh does not format
  // every key again.
  final _labels = <QueryId, String>{};

  /// One row per cached query, newest first.
  List<QueryView> get queries => _queries;

  /// Number of queries with a fetch running.
  int get fetchingCount => statusCounts[QueryStatus.fetching] ?? 0;

  /// Number of rows in each status, every status present, zero included.
  Map<QueryStatus, int> get statusCounts => _counts ??= _countStatuses();
  Map<QueryStatus, int>? _counts;

  Map<QueryStatus, int> _countStatuses() {
    final counts = {for (final s in QueryStatus.values) s: 0};
    for (final q in _queries) {
      counts[q.status] = counts[q.status]! + 1;
    }
    return Map.unmodifiable(counts);
  }

  /// The id of the selected row. Kept when the query leaves the cache, so
  /// the row is selected again if the key comes back.
  QueryId? get selectedId => _selectedId;

  /// The selected row as of the last refresh, or `null` when nothing is
  /// selected or the query left the cache.
  QueryView? get selected {
    final id = _selectedId;
    if (id == null) return null;
    for (final q in _queries) {
      if (q.id == id) return q;
    }
    return null;
  }

  /// Selects the row with [id].
  void select(QueryId id) {
    if (_selectedId == id) return;
    _selectedId = id;
    _actionNotice = null;
    notifyListeners();
  }

  /// Why the last action on the selected query did nothing, until the next
  /// action or selection.
  String? get actionNotice => _actionNotice;
  String? _actionNotice;

  /// Rebuilds the rows now instead of on the next frame. Used by tests.
  @visibleForTesting
  void refreshNow() => _refresh();

  // ── Actions on the selected query ──────────────────────────────────────────

  /// Whether the selected query supports [reset], [remove] and the
  /// triggers: the core offers them for regular queries only.
  bool get canEditSelected => !(selected?.snapshot.isInfinite ?? true);

  /// Whether the selected query is in a triggered state that [restore] can
  /// undo.
  bool get canRestoreSelected => _restorePoints.containsKey(_selectedId);

  // State to restore per query, and the state the trigger applied: when the
  // query moves on from the applied state (a fetch, setQueryData), the
  // restore point is stale and is dropped.
  final _restorePoints =
      <QueryId, ({QoraState<Object?> saved, QoraState<Object?> applied})>{};

  /// Invalidates the selected query: observed, it refetches; unobserved, it
  /// is only marked stale.
  void invalidate() => _act(
        (q) => q.snapshot.isInfinite
            ? client.invalidateInfiniteQuery(q.key)
            : client.invalidate(q.key),
      );

  /// Puts the selected query back in `Initial`. A query watched by a
  /// fetching `watchQuery` then refetches through an invalidation, which
  /// trackers see; an observe-only or disabled watcher stays on `Initial`.
  /// A fetch already running is left to land instead of being doubled.
  void reset() => _act(
        (q) {
          _restorePoints.remove(q.id);
          final fetching = client.debugQuerySnapshot(q.key)?.fetchStatus ==
              FetchStatus.fetching;
          client.debugSetQueryState(q.key, const Initial<Object?>());
          if (!fetching && client.hasActiveWatcher(q.key)) {
            client.invalidate(q.key);
          }
        },
        regularOnly: true,
      );

  /// Removes the selected query from the cache.
  void remove() => _act((q) => client.removeQuery(q.key), regularOnly: true);

  /// Shows the selected query as loading, keeping its data, until
  /// [restore].
  void triggerLoading() =>
      _trigger((data) => Loading<Object?>(previousData: data));

  /// Puts the selected query in `Failure`, keeping its data, until
  /// [restore].
  void triggerError() => _trigger(
        (data) => Failure<Object?>(
          error: Exception('Triggered from Qora DevTools'),
          previousData: data,
        ),
      );

  /// Writes [value] at [path] (map keys and list indexes) in the data of
  /// the selected query, as a `Success` updated now. Unlike `setQueryData`,
  /// a pending `markStale` is kept, so the next mount still refetches.
  ///
  /// Returns why the edit was refused, or `null` once applied. Only JSON
  /// data is editable, and the result must still match the query's type.
  String? editSelectedData(List<Object> path, Object? value) {
    final q = selected;
    if (q == null) return 'No query is selected.';
    if (q.snapshot.isInfinite) return 'Infinite queries cannot be edited.';
    final live = client.debugQuerySnapshot(q.key);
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
      client.debugSetQueryState(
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
    _actionNotice = null;
    return null;
  }

  /// Puts the selected query back in the state it had before the first
  /// trigger.
  void restore() {
    final q = selected;
    final point = q == null ? null : _restorePoints.remove(q.id);
    if (q == null || point == null) return;
    // Rows refresh once per frame: a write may have landed since, and
    // restoring over it would bring old data back.
    if (_isLive(q, point.applied)) {
      client.debugSetQueryState(q.key, point.saved);
      _actionNotice = null;
    } else {
      _actionNotice = _changedSinceTrigger;
    }
    notifyListeners();
  }

  bool _isLive(QueryView q, QoraState<Object?> applied) =>
      identical(client.debugQuerySnapshot(q.key)?.state, applied);

  void _trigger(QoraState<Object?> Function(Object? data) build) => _act(
        (q) {
          // The row may be a frame old; act on the live state.
          final live = client.debugQuerySnapshot(q.key)?.state;
          if (live == null) return;
          // Chained triggers keep the first saved state, so Restore goes
          // back to the real one.
          final point = _restorePoints[q.id];
          final saved = point != null && identical(live, point.applied)
              ? point.saved
              : live;
          client.debugSetQueryState(q.key, build(live.dataOrNull));
          final applied = client.debugQuerySnapshot(q.key)!.state;
          _restorePoints[q.id] = (saved: saved, applied: applied);
          notifyListeners();
        },
        regularOnly: true,
      );

  void _act(void Function(QueryView q) action, {bool regularOnly = false}) {
    final q = selected;
    if (q == null || (regularOnly && q.snapshot.isInfinite)) return;
    if (_actionNotice != null) {
      _actionNotice = null;
      notifyListeners();
    }
    action(q);
  }

  // ── Refresh ────────────────────────────────────────────────────────────────

  void _markDirty() {
    if (_dirty || _disposed) return;
    _dirty = true;
    _schedule(_refresh);
  }

  void _refresh() {
    _dirty = false;
    if (_disposed) return;
    final next = _read();
    _dropStaleRestorePoints(next);
    if (_sameRows(_queries, next)) return;
    _queries = next;
    _counts = null;
    notifyListeners();
  }

  List<QueryView> _read() {
    final snapshots = client.debugQuerySnapshots();
    final seen = <QueryId>{};
    final views = <QueryView>[];
    for (final s in snapshots) {
      final id = QueryId(QueryView.encodeKey(s.key), isInfinite: s.isInfinite);
      seen.add(id);
      final label = _labels.putIfAbsent(id, () => QueryView.formatKey(s.key));
      views.add(QueryView.reuse(s, id: id, label: label));
    }
    _labels.removeWhere((id, _) => !seen.contains(id));
    views.sort((a, b) {
      final byAge = b.snapshot.createdAt.compareTo(a.snapshot.createdAt);
      return byAge != 0 ? byAge : a.id.toString().compareTo(b.id.toString());
    });
    return List.unmodifiable(views);
  }

  void _dropStaleRestorePoints(List<QueryView> rows) {
    if (_restorePoints.isEmpty) return;
    final states = {for (final q in rows) q.id: q.snapshot.state};
    _restorePoints.removeWhere((id, point) {
      final stale = !identical(states[id], point.applied);
      // The Restore button of the selected query disappears: say why.
      if (stale && id == _selectedId && states.containsKey(id)) {
        _actionNotice = _changedSinceTrigger;
      }
      return stale;
    });
  }

  static const _changedSinceTrigger =
      'The query changed since the trigger, so there is nothing to restore.';

  static bool _sameRows(List<QueryView> a, List<QueryView> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!a[i].sameAs(b[i])) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    _events.cancel();
    _ticker.cancel();
    super.dispose();
  }
}
