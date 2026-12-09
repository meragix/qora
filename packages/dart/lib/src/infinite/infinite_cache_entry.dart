import 'dart:async';

import 'package:meta/meta.dart';
import 'package:qora/src/client/qora_client.dart';
import 'package:qora/src/config/qora_options.dart';
import 'package:qora/src/state/qora_state.dart';

import 'infinite_query_observer.dart';
import 'infinite_query_state.dart';

/// A reactive cache entry for an infinite (paginated) query.
///
/// Mirrors the design of `CacheEntry` from the regular query cache, but
/// stores [InfiniteQueryState] instead of [QoraState].
///
/// Used internally by [QoraClient] and [InfiniteQueryObserver]. Not part of
/// the public API.
class InfiniteCacheEntry<TData, TPageParam> {
  InfiniteQueryState<TData, TPageParam> _state;

  /// When this entry was first inserted into the cache.
  final DateTime createdAt;

  /// When this entry was last accessed (read or written).
  ///
  /// Updated on every [touch], [addSubscriber], [removeSubscriber], and
  /// [updateState] call. Used by [shouldEvict] for LRU-style eviction.
  DateTime lastAccessedAt;

  int _subscriberCount = 0;

  /// Called after every change a debug snapshot shows: state, observer
  /// count, stale flag. Set by [QoraClient] to feed
  /// [QoraClient.debugCacheEvents]; not for application code.
  @internal
  void Function()? onDebugChange;

  /// Garbage-collection timer, scheduled after the last subscriber
  /// unsubscribes and [QoraOptions.gcTime] has elapsed.
  Timer? gcTimer;

  final StreamController<InfiniteQueryState<TData, TPageParam>> _controller;
  bool _isDisposed = false;

  InfiniteCacheEntry({
    required InfiniteQueryState<TData, TPageParam> state,
    DateTime? createdAt,
  })  : _state = state,
        createdAt = createdAt ?? DateTime.now(),
        lastAccessedAt = createdAt ?? DateTime.now(),
        _controller =
            StreamController<InfiniteQueryState<TData, TPageParam>>.broadcast();

  // ── State ────────────────────────────────────────────────────────────────

  /// The current query state.
  InfiniteQueryState<TData, TPageParam> get state => _state;

  /// A stream that immediately replays the current state to new subscribers,
  /// then forwards all future [updateState] calls.
  ///
  /// Multiple concurrent subscribers are supported (broadcast stream).
  Stream<InfiniteQueryState<TData, TPageParam>> get stream async* {
    if (_isDisposed) return;
    yield _state;
    yield* _controller.stream;
  }

  /// Reset this entry to [InfiniteInitial], preserving the correct runtime
  /// type parameters.
  ///
  /// Prefer this over calling `updateState(const InfiniteInitial())` through
  /// an erased `InfiniteCacheEntry<dynamic, dynamic>` reference — doing so
  /// would push `InfiniteInitial<dynamic, dynamic>` into a typed stream and
  /// cause a runtime [TypeError].
  void reset() => updateState(const InfiniteInitial());

  /// Push [newState] to all active subscribers and update internal state.
  ///
  /// No-op if this entry has been [dispose]d.
  void updateState(InfiniteQueryState<TData, TPageParam> newState) {
    if (_isDisposed) return;
    _state = newState;
    lastAccessedAt = DateTime.now();
    if (!_controller.isClosed) {
      _controller.add(newState);
    }
    onDebugChange?.call();
  }

  // ── Subscriber tracking ──────────────────────────────────────────────────

  /// Whether this entry currently has at least one active stream subscriber.
  bool get isActive => _subscriberCount > 0;

  /// Number of active stream subscribers.
  int get subscriberCount => _subscriberCount;

  /// Increment subscriber count and refresh [lastAccessedAt].
  void addSubscriber() {
    _subscriberCount++;
    touch();
    onDebugChange?.call();
  }

  /// Decrement subscriber count.
  void removeSubscriber() {
    if (_subscriberCount > 0) _subscriberCount--;
    touch();
    onDebugChange?.call();
  }

  // ── Eviction ─────────────────────────────────────────────────────────────

  /// Refresh [lastAccessedAt] to prevent premature eviction.
  void touch() => lastAccessedAt = DateTime.now();

  /// Returns `true` when the entry has been idle longer than [gcTime]
  /// and is safe to garbage-collect.
  bool shouldEvict(Duration gcTime) =>
      DateTime.now().difference(lastAccessedAt) > gcTime;

  // ── Lifecycle ────────────────────────────────────────────────────────────

  /// Whether this entry has been disposed.
  bool get isDisposed => _isDisposed;

  /// Release all resources held by this entry.
  ///
  /// Cancels [gcTimer] and closes the internal stream controller.
  /// The entry **must not** be used after calling [dispose].
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    onDebugChange = null;
    gcTimer?.cancel();
    _controller.close();
  }
}
