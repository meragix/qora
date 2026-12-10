import 'package:flutter/foundation.dart';

/// What a timeline row records.
enum TimelineEventType {
  /// `setQueryData` wrote to the cache, optimistically or not.
  optimisticUpdate,

  /// A mutation started.
  mutationStarted,

  /// A mutation succeeded.
  mutationSuccess,

  /// A mutation failed.
  mutationError,

  /// A query refetched.
  fetchStarted,

  /// A fetch succeeded.
  fetchSuccess,

  /// A fetch failed.
  fetchError,

  /// A query was invalidated.
  queryInvalidated,

  /// A key fetched for the first time.
  queryCreated,

  /// The whole cache was cleared.
  cacheCleared,

  /// A fetch was cancelled.
  queryCancelled,

  /// A query left the cache (garbage collection or `removeQuery`).
  queryRemoved,

  /// A query was marked stale without a refetch.
  queryMarkedStale;

  /// The label of the row.
  String get displayName => switch (this) {
        optimisticUpdate => 'Optimistic Update',
        mutationStarted => 'Mutation Started',
        mutationSuccess => 'Mutation Success',
        mutationError => 'Mutation Error',
        fetchStarted => 'Fetch Started',
        fetchSuccess => 'Fetch Success',
        fetchError => 'Fetch Error',
        queryInvalidated => 'Invalidated',
        queryCreated => 'Query Created',
        cacheCleared => 'Cache Cleared',
        queryCancelled => 'Query Cancelled',
        queryRemoved => 'Query Removed',
        queryMarkedStale => 'Marked Stale',
      };
}

/// One timeline row.
@immutable
class TimelineEvent {
  /// Records [type] at [timestamp].
  const TimelineEvent({
    required this.type,
    required this.timestamp,
    this.key,
    this.mutationId,
    this.duration,
  });

  /// What happened.
  final TimelineEventType type;

  /// The key the tracker reported, or `null` for cache-wide events.
  final String? key;

  /// The mutation the event belongs to.
  final String? mutationId;

  /// When it was recorded.
  final DateTime timestamp;

  /// Milliseconds since the matching start, on fetch and mutation results.
  final int? duration;
}
