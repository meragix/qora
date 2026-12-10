import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:qora/qora.dart';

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
  fresh;

  /// The status of [snapshot].
  static QueryStatus of(QueryDebugSnapshot snapshot) {
    if (snapshot.fetchStatus == FetchStatus.fetching) return fetching;
    if (snapshot.fetchStatus == FetchStatus.paused) return paused;
    if (snapshot.state is Failure) return error;
    if (snapshot.observerCount == 0) return inactive;
    if (snapshot.isStale) return stale;
    return fresh;
  }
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

/// One row of the Queries tab: a [QueryDebugSnapshot] with what the list
/// needs precomputed.
@immutable
class QueryView {
  /// Builds the row for [snapshot]. [label] and [id] are passed in so the
  /// controller can reuse them across refreshes instead of re-encoding the
  /// key every time.
  const QueryView._({
    required this.id,
    required this.label,
    required this.snapshot,
    required this.status,
  });

  /// Builds the row for [snapshot], encoding its key.
  factory QueryView.from(QueryDebugSnapshot snapshot) => QueryView.reuse(
        snapshot,
        id: QueryId(
          encodeKey(snapshot.key),
          isInfinite: snapshot.isInfinite,
        ),
        label: formatKey(snapshot.key),
      );

  /// Builds the row for [snapshot] with an [id] and [label] computed earlier
  /// for the same key.
  factory QueryView.reuse(
    QueryDebugSnapshot snapshot, {
    required QueryId id,
    required String label,
  }) =>
      QueryView._(
        id: id,
        label: label,
        snapshot: snapshot,
        status: QueryStatus.of(snapshot),
      );

  /// Row identity, stable across refreshes.
  final QueryId id;

  /// The key as shown in the list: `users › 42`.
  final String label;

  /// What the cache held when the row was built.
  final QueryDebugSnapshot snapshot;

  /// The status dot.
  final QueryStatus status;

  /// When the data was last written, or `null` when the query holds no
  /// data written by a successful fetch or `setQueryData`.
  DateTime? get updatedAt => switch (snapshot.state) {
        Success(:final updatedAt) => updatedAt,
        _ => null,
      };

  /// The normalised key.
  List<dynamic> get key => snapshot.key;

  /// When the data was last written, or `null` without data.
  DateTime? get dataUpdatedAt => switch (snapshot.state) {
        Success(:final updatedAt) => updatedAt,
        _ => null,
      };

  /// When fresh data becomes stale, or `null` when it never does or the
  /// query has no fresh data.
  DateTime? get staleAt {
    final updatedAt = dataUpdatedAt;
    final staleTime = snapshot.options?.staleTime;
    if (updatedAt == null || staleTime == null || snapshot.isInfinite) {
      return null;
    }
    return updatedAt.add(staleTime);
  }

  /// Whether this row would render differently from [other].
  bool sameAs(QueryView other) =>
      other.id == id &&
      other.status == status &&
      other.snapshot.observerCount == snapshot.observerCount &&
      other.snapshot.isStale == snapshot.isStale &&
      other.dataUpdatedAt == dataUpdatedAt &&
      other.snapshot.gcAt == snapshot.gcAt &&
      // Infinite snapshots build a new state object on every read: compare
      // what it holds rather than the object.
      other.snapshot.state.runtimeType == snapshot.state.runtimeType &&
      identical(other.snapshot.state.dataOrNull, snapshot.state.dataOrNull) &&
      identical(other.snapshot.state.errorOrNull, snapshot.state.errorOrNull);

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
