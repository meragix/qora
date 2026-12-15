import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:qora_devtools_overlay/src/model/query_options_view.dart';

/// The status a query row shows, derived from the cache.
///
/// One status per row, in priority order: a running fetch hides everything
/// else, then a paused one, then an error, then an unobserved query, then
/// stale or fresh data.
enum QueryStatus {
  /// A fetch is running.
  fetching,

  /// A fetch is waiting for the network (offline, `NetworkMode.online`).
  paused,

  /// The last fetch failed.
  error,

  /// No widget, hook or stream watches the query; it will be garbage
  /// collected.
  inactive,

  /// Observed, and the next mount or fetch would refetch.
  stale,

  /// Observed, and the data is within its stale time.
  fresh,
}

/// Identifies a query row: infinite and regular queries may share a key.
@immutable
class QueryId {
  /// Creates the id of the query with [key].
  const QueryId(this.key, {this.isInfinite = false});

  /// The JSON-encoded normalised key.
  final String key;

  /// Whether the query is an infinite query.
  final bool isInfinite;

  @override
  bool operator ==(Object other) =>
      other is QueryId && other.key == key && other.isInfinite == isInfinite;

  @override
  int get hashCode => Object.hash(key, isInfinite);

  @override
  String toString() => isInfinite ? '$key (infinite)' : key;
}

/// The kind of state a query holds, as the core models it.
enum QueryPhase {
  /// Never fetched, or reset.
  initial,

  /// A first fetch, or a refetch shown as loading.
  loading,

  /// Holds data.
  success,

  /// The last fetch failed.
  failure,
}

/// One row of the Queries tab: what the cache held for one query when the
/// row was built, with what the list needs precomputed.
@immutable
class QueryView {
  /// Describes the query with [id].
  const QueryView({
    required this.id,
    required this.label,
    required this.key,
    required this.status,
    required this.phase,
    required this.observerCount,
    required this.isStale,
    required this.createdAt,
    required this.gcTime,
    this.data,
    this.error,
    this.dataUpdatedAt,
    this.gcAt,
    this.options,
  });

  /// Row identity, stable across refreshes.
  final QueryId id;

  /// The key as shown in the list: `users › 42`.
  final String label;

  /// The normalised key.
  final List<dynamic> key;

  /// The status dot.
  final QueryStatus status;

  /// The kind of state the query holds.
  final QueryPhase phase;

  /// The data, or the previous data while loading or after an error.
  final Object? data;

  /// The error of the last failed fetch.
  final Object? error;

  /// When the data was last written, or `null` without data.
  final DateTime? dataUpdatedAt;

  /// Widgets, hooks and streams watching the query.
  final int observerCount;

  /// Whether the next mount or fetch would refetch.
  final bool isStale;

  /// When the query entered the cache.
  final DateTime createdAt;

  /// How long the query stays cached once unobserved.
  final Duration gcTime;

  /// When the query will be garbage collected, if it is scheduled.
  final DateTime? gcAt;

  /// The options of the last fetch, or `null` before it.
  final QueryOptionsView? options;

  /// Whether the query is an infinite query.
  bool get isInfinite => id.isInfinite;

  /// When fresh data becomes stale, or `null` when it never does or the
  /// query has no fresh data.
  DateTime? get staleAt {
    final updatedAt = dataUpdatedAt;
    final staleTime = options?.staleTime;
    if (updatedAt == null || staleTime == null || isInfinite) return null;
    return updatedAt.add(staleTime);
  }

  /// Whether this row would render differently from [other].
  bool sameAs(QueryView other) =>
      other.id == id &&
      other.status == status &&
      other.phase == phase &&
      other.observerCount == observerCount &&
      other.isStale == isStale &&
      other.dataUpdatedAt == dataUpdatedAt &&
      other.gcAt == gcAt &&
      // Infinite queries build a new state object on every read: compare
      // what it holds rather than the object.
      identical(other.data, data) &&
      identical(other.error, error);

  /// The JSON encoding used as row identity. Key parts are encoded like the
  /// core encodes them, with their `toJson()`, so distinct keys never share a
  /// row; a part without one falls back to `toString()`.
  static String encodeKey(List<dynamic> key) => _encode(key);

  /// `['users', 42, {'page': 1}]` becomes `users  ›  42  ›  {"page":1}`.
  static String formatKey(List<dynamic> key) => key.map((part) {
        if (part == null ||
            part is String ||
            part is num ||
            part is bool ||
            part is Enum ||
            part is DateTime) {
          return '$part';
        }
        return _encode(part);
      }).join('  ›  ');

  /// Never throws: infinite query keys reach the cache without being
  /// encoded, so a part whose toJson() is not encodable must still get a
  /// row. The fallback encodes every non-JSON part with toString().
  static String _encode(Object? value) {
    try {
      return jsonEncode(value, toEncodable: _encodable);
    } catch (_) {
      return jsonEncode(value, toEncodable: (part) => part.toString());
    }
  }

  static Object? _encodable(Object? part) {
    try {
      // ignore: avoid_dynamic_calls
      return (part as dynamic).toJson();
    } catch (_) {
      return part.toString();
    }
  }
}
