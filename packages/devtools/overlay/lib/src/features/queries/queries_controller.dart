import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:qora_devtools_overlay/src/model/query_options_view.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/source/inspectable.dart';
import 'package:qora_devtools_overlay/src/source/query_source.dart';

/// Runs a callback before the next frame.
typedef FrameScheduler = void Function(VoidCallback callback);

void _nextFrame(VoidCallback callback) =>
    SchedulerBinding.instance.scheduleFrameCallback((_) => callback());

/// The Queries tab state, read from the cache through [source].
///
/// Reads the rows and refreshes on cache changes, at most once per frame:
/// a refetch of 50 queries costs one rebuild. A one-second tick also
/// refreshes, because data turns stale with time and no event says so.
/// Listeners are notified only when a row would render differently.
///
/// Created when the panel opens and disposed when it closes, so a closed
/// panel costs nothing.
class QueriesController extends ChangeNotifier {
  /// Watches the cache through [source].
  ///
  /// [schedule] defers a refresh to the next frame; tests pass a microtask
  /// scheduler. [tick] is the period of the time-based refresh.
  QueriesController(
    this.source, {
    FrameScheduler schedule = _nextFrame,
    Duration tick = const Duration(seconds: 1),
  }) : _schedule = schedule {
    _queries = source.read().rows;
    _events = source.changes.listen((_) => _markDirty());
    _ticker = Timer.periodic(tick, (_) => _markDirty());
  }

  /// Reads and writes the cache.
  final QuerySource source;

  final FrameScheduler _schedule;
  late final StreamSubscription<Object?> _events;
  late final Timer _ticker;

  List<QueryView> _queries = const [];
  QueryId? _selectedId;
  bool _dirty = false;
  bool _disposed = false;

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
  bool get canEditSelected => !(selected?.isInfinite ?? true);

  /// Whether the selected query is in a triggered state that [restore] can
  /// undo.
  bool get canRestoreSelected => source.canRestore(_selectedId);

  /// The client defaults the Options tab compares the selected query with.
  QueryOptionsView get defaults => source.defaults;

  /// [value] as the data viewers show it, through [query]'s toJson option.
  Object? inspect(QueryView query, Object? value) =>
      toInspectable(value, toJson: query.options?.toJson);

  /// Invalidates the selected query: observed, it refetches; unobserved, it
  /// is only marked stale.
  void invalidate() => _act(source.invalidate);

  /// Puts the selected query back in `Initial`; see [QuerySource.reset].
  void reset() => _act(source.reset, regularOnly: true);

  /// Removes the selected query from the cache.
  void remove() => _act(source.remove, regularOnly: true);

  /// Shows the selected query as loading, keeping its data, until
  /// [restore].
  void triggerLoading() => _act((q) {
        source.triggerLoading(q);
        notifyListeners();
      }, regularOnly: true);

  /// Puts the selected query in `Failure`, keeping its data, until
  /// [restore].
  void triggerError() => _act((q) {
        source.triggerError(q);
        notifyListeners();
      }, regularOnly: true);

  /// Writes [value] at [path] in the data of the selected query; see
  /// [QuerySource.editData]. Returns why the edit was refused, or `null`
  /// once applied.
  String? editSelectedData(List<Object> path, Object? value) {
    final q = selected;
    if (q == null) return 'No query is selected.';
    final refused = source.editData(q, path, value);
    if (refused == null) _actionNotice = null;
    return refused;
  }

  /// Puts the selected query back in the state it had before the first
  /// trigger, or says why it cannot.
  void restore() {
    final q = selected;
    if (q == null || !source.canRestore(q.id)) return;
    _actionNotice = source.restore(q) ? null : _changedSinceTrigger;
    notifyListeners();
  }

  void _act(void Function(QueryView q) action, {bool regularOnly = false}) {
    final q = selected;
    if (q == null || (regularOnly && q.isInfinite)) return;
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
    final (:rows, :lostRestorePoints) = source.read();
    // The Restore button of the selected query disappears: say why.
    if (lostRestorePoints.contains(_selectedId)) {
      _actionNotice = _changedSinceTrigger;
    }
    if (_sameRows(_queries, rows)) return;
    _queries = rows;
    _counts = null;
    notifyListeners();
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
