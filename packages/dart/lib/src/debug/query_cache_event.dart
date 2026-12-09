import 'package:meta/meta.dart';
import 'package:qora/src/client/qora_client.dart';

/// What happened to a cache entry, as reported by
/// [QoraClient.debugCacheEvents].
enum QueryCacheEventType {
  /// An entry was created for a key that had none.
  added,

  /// Something a [QoraClient.debugQuerySnapshot] shows changed: state, fetch
  /// status, observer count or a [QoraClient.markStale].
  ///
  /// Time passing emits nothing: data going stale after `staleTime` and an
  /// entry reaching its `gcAt` are not events.
  updated,

  /// The entry left the cache: [QoraClient.removeQuery], [QoraClient.clear],
  /// garbage collection or LRU eviction.
  removed,
}

/// One change to the query cache, emitted by [QoraClient.debugCacheEvents].
///
/// An event names the entry; it does not carry its state. Read the current
/// state with [QoraClient.debugQuerySnapshot] when you handle the event, so a
/// burst of events never leaves you with an outdated copy.
@immutable
final class QueryCacheEvent {
  /// Creates an event. Emitted by [QoraClient]; build one yourself only in
  /// tests.
  const QueryCacheEvent({
    required this.type,
    required this.key,
    this.isInfinite = false,
  });

  /// What happened.
  final QueryCacheEventType type;

  /// The normalised key of the entry.
  final List<dynamic> key;

  /// Whether the entry belongs to an infinite query. Infinite and regular
  /// queries live in separate caches and may share a key.
  final bool isInfinite;

  @override
  String toString() =>
      'QueryCacheEvent(${type.name}, $key${isInfinite ? ', infinite' : ''})';
}
