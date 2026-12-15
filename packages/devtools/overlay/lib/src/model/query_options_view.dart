import 'package:flutter/foundation.dart';

/// The options of a query, or the client defaults, as the Options tab
/// shows them.
@immutable
class QueryOptionsView {
  /// Describes a set of options.
  const QueryOptionsView({
    required this.staleTime,
    required this.gcTime,
    required this.retryCount,
    required this.retryDelay,
    required this.networkMode,
    required this.refetchOnWindowFocus,
    required this.refetchOnReconnect,
    required this.keepPreviousData,
    required this.structuralSharing,
    required this.enabled,
    this.refetchInterval,
    this.tags = const [],
    this.toJson,
  });

  /// Time before data turns stale.
  final Duration staleTime;

  /// Time an unobserved query stays cached.
  final Duration gcTime;

  /// Retries after a failed fetch.
  final int retryCount;

  /// Base delay between retries.
  final Duration retryDelay;

  /// The network mode, by name.
  final String networkMode;

  /// Whether the query refetches when the app regains focus.
  final bool refetchOnWindowFocus;

  /// Whether the query refetches when the network comes back.
  final bool refetchOnReconnect;

  /// Polling period, or `null` without polling.
  final Duration? refetchInterval;

  /// Whether the previous data is kept while a new key loads.
  final bool keepPreviousData;

  /// Whether unchanged parts of new data keep their old instances.
  final bool structuralSharing;

  /// Whether the query fetches at all.
  final bool enabled;

  /// The tags the query provides, as text.
  final List<String> tags;

  /// The query's serializer for the data viewers, if it sets one.
  final Object? Function(Object? data)? toJson;
}
