import 'package:flutter/foundation.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// Order of the Queries list.
enum QuerySort {
  /// Most urgent status first (fetching, paused, error, ...), then by key.
  status,

  /// Most recently updated data first; queries without data last.
  updated,

  /// Alphabetical by formatted key.
  key,
}

/// Overlay preferences, kept in memory by the host for the life of the
/// overlay: closing the panel keeps them, restarting the app resets them.
class DevtoolsSettings extends ChangeNotifier {
  ThemePreference _theme = ThemePreference.system;
  QuerySort _sort = QuerySort.status;
  bool _descending = false;
  Set<QueryStatus> _statuses = const {};
  bool _hideInactive = false;

  /// Light, dark, or following the platform.
  ThemePreference get theme => _theme;
  set theme(ThemePreference value) {
    if (value == _theme) return;
    _theme = value;
    notifyListeners();
  }

  /// Order of the Queries list.
  QuerySort get sort => _sort;
  set sort(QuerySort value) {
    if (value == _sort) return;
    _sort = value;
    notifyListeners();
  }

  /// Whether [sort] runs backwards.
  bool get descending => _descending;
  set descending(bool value) {
    if (value == _descending) return;
    _descending = value;
    notifyListeners();
  }

  /// Statuses the Queries list is narrowed to, from the header chips;
  /// empty shows every status.
  Set<QueryStatus> get statuses => _statuses;

  /// Adds [status] to the chip filter, or removes it when already there.
  void toggleStatus(QueryStatus status) {
    final next = {..._statuses};
    if (!next.remove(status)) next.add(status);
    _statuses = Set.unmodifiable(next);
    notifyListeners();
  }

  /// Hides queries no widget watches, unless the Inactive chip is on.
  bool get hideInactive => _hideInactive;
  set hideInactive(bool value) {
    if (value == _hideInactive) return;
    _hideInactive = value;
    notifyListeners();
  }
}

/// The rows of [queries] the list shows, in display order: the ones whose
/// label contains [search] (case insensitive), narrowed by the chip
/// [statuses] and [hideInactive], sorted by [sort].
List<QueryView> arrangeQueries(
  List<QueryView> queries, {
  String search = '',
  Set<QueryStatus> statuses = const {},
  bool hideInactive = false,
  QuerySort sort = QuerySort.status,
  bool descending = false,
}) {
  final needle = search.toLowerCase();
  final rows = [
    for (final q in queries)
      if ((needle.isEmpty || q.label.toLowerCase().contains(needle)) &&
          (statuses.isEmpty || statuses.contains(q.status)) &&
          !(hideInactive &&
              q.status == QueryStatus.inactive &&
              !statuses.contains(QueryStatus.inactive)))
        q,
  ];
  int byKey(QueryView a, QueryView b) {
    final c = a.label.compareTo(b.label);
    return c != 0 ? c : a.id.toString().compareTo(b.id.toString());
  }

  final compare = switch (sort) {
    QuerySort.status => (QueryView a, QueryView b) {
        final c = a.status.index.compareTo(b.status.index);
        return c != 0 ? c : byKey(a, b);
      },
    QuerySort.updated => (QueryView a, QueryView b) {
        final ua = a.dataUpdatedAt, ub = b.dataUpdatedAt;
        if (ua == null || ub == null) {
          if (ua != ub) return ua == null ? 1 : -1;
          return byKey(a, b);
        }
        final c = ub.compareTo(ua);
        return c != 0 ? c : byKey(a, b);
      },
    QuerySort.key => byKey,
  };
  rows.sort(descending ? (a, b) => compare(b, a) : compare);
  return rows;
}
