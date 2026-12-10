import 'package:meta/meta.dart';
import 'package:qora/src/client/qora_client.dart';
import 'package:qora/src/config/qora_options.dart';
import 'package:qora/src/network/fetch_status.dart';
import 'package:qora/src/state/qora_state.dart';

/// What the cache holds for one query at the moment it was read, for
/// debugging tools.
///
/// Returned by [QoraClient.debugQuerySnapshot] and
/// [QoraClient.debugQuerySnapshots]. It is a copy: it does not change when
/// the query does. Listen to [QoraClient.debugCacheEvents] to know when to
/// read a new one.
@immutable
final class QueryDebugSnapshot {
  /// Creates a snapshot. Built by [QoraClient]; build one yourself only in
  /// tests.
  const QueryDebugSnapshot({
    required this.key,
    required this.state,
    required this.fetchStatus,
    required this.observerCount,
    required this.isStale,
    required this.createdAt,
    required this.lastAccessedAt,
    required this.gcTime,
    this.isInfinite = false,
    this.options,
    this.gcAt,
  });

  /// The normalised key.
  final List<dynamic> key;

  /// Whether this is an infinite query.
  final bool isInfinite;

  /// The query state.
  ///
  /// For an infinite query, the data is the `InfiniteData` with every loaded
  /// page: `InfiniteInitial`, `InfiniteLoading`, `InfiniteSuccess` and
  /// `InfiniteFailure` map to [Initial], [Loading], [Success] and [Failure].
  /// Loading a next or previous page shows as [fetchStatus], not as
  /// [Loading].
  final QoraState<Object?> state;

  /// Whether a fetch is running, paused offline, or neither.
  final FetchStatus fetchStatus;

  /// Number of active watchers (widgets, hooks, `watchQuery` streams).
  /// Zero means the query is inactive and will be garbage collected at
  /// [gcAt].
  final int observerCount;

  /// Whether the next mount or fetch would refetch: the data is older than
  /// the `staleTime` of the last fetch, the query was marked stale, or the
  /// state is not [Success]. Always `false` for an infinite query, which has
  /// no stale time.
  final bool isStale;

  /// When the entry was created.
  final DateTime createdAt;

  /// When the entry was last read or written.
  final DateTime lastAccessedAt;

  /// The options of the most recent fetch, defaults included. `null` when
  /// the entry was never fetched (set with [QoraClient.setQueryData],
  /// hydrated, seeded from `initialData`) and for infinite queries.
  final QoraOptions? options;

  /// How long the entry stays cached once inactive.
  final Duration gcTime;

  /// The earliest time the entry may be garbage collected. `null` while the
  /// query has observers, and for an infinite query never observed, which
  /// is not collected. A fetch still running at that time delays the
  /// collection until it settles.
  final DateTime? gcAt;

  @override
  String toString() => 'QueryDebugSnapshot($key, ${state.runtimeType}, '
      '${fetchStatus.name}, observers: $observerCount, stale: $isStale)';
}
