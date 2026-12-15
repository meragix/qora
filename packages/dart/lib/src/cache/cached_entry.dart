import 'dart:async';

import 'package:meta/meta.dart';
import 'package:qora/src/client/qora_client.dart';
import 'package:qora/src/config/qora_options.dart';
import 'package:qora/src/state/qora_state.dart';

/// An entry in the query cache.
///
/// Holds the current [QoraState] and manages a reactive broadcast stream so
/// that all active subscribers instantly receive every state transition,
/// whether triggered by a fetch, [QoraClient.setQueryData], or an
/// invalidation.
///
/// Each entry also tracks subscriber count and expiry timers, enabling
/// automatic garbage collection when no one is watching.
class CacheEntry<T> {
  QoraState<T> _state;

  /// When this entry was first inserted into the cache.
  final DateTime createdAt;

  /// When this entry was last accessed (read or written).
  ///
  /// Updated on every [touch], [addSubscriber], [removeSubscriber], and
  /// [updateState] call. Used by [shouldEvict] to implement LRU eviction.
  DateTime lastAccessedAt;

  int _subscriberCount = 0;

  /// Called after every change a debug snapshot shows: state, observer
  /// count, stale flag. Set by [QoraClient] to feed
  /// [QoraClient.debugCacheEvents]; not for application code.
  @internal
  void Function()? onDebugChange;

  /// The [QoraOptions] used on the most recent fetch.
  ///
  /// Set by [QoraClient] after each fetch completes. `null` for entries
  /// pre-populated via `initialData` that have not yet been fetched.
  /// Used by [QoraClient.invalidateQueries] to filter by options metadata
  /// (e.g. `staleTime`, custom tags).
  QoraOptions? lastOptions;

  /// Periodic refetch timer, set by [QoraClient.watchQuery] when
  /// [QoraOptions.refetchInterval] is configured.
  Timer? refetchTimer;

  /// Garbage-collection timer, scheduled after the last subscriber
  /// unsubscribes and [QoraOptions.gcTime] has elapsed.
  Timer? gcTimer;

  final StreamController<QoraState<T>> _controller;
  final StreamController<void> _invalidations =
      StreamController<void>.broadcast();
  bool _isDisposed = false;
  bool _forcedStale = false;

  CacheEntry({required QoraState<T> state, DateTime? createdAt})
      : _state = state,
        createdAt = createdAt ?? DateTime.now(),
        lastAccessedAt = createdAt ?? DateTime.now(),
        _controller = StreamController<QoraState<T>>.broadcast();

  // ── State ────────────────────────────────────────────────────────────────

  /// The current query state.
  QoraState<T> get state => _state;

  /// A stream that immediately replays the current state to new subscribers,
  /// then forwards all future [updateState] calls.
  ///
  /// Multiple concurrent subscribers are supported (broadcast stream).
  /// This is the key property that makes [QoraClient.setQueryData] and
  /// [QoraClient.invalidate] push updates to all active [QoraClient.watchQuery] streams.
  Stream<QoraState<T>> get stream async* {
    if (_isDisposed) return;
    yield _state;
    yield* _controller.stream;
  }

  /// Push [newState] to all active subscribers and update internal state.
  ///
  /// No-op if this entry has been [dispose]d.
  void updateState(QoraState<T> newState) => _setState(newState);

  void _setState(QoraState<T> newState, {bool keepForcedStale = false}) {
    if (_isDisposed) return;
    _state = newState;
    if (!keepForcedStale) _forcedStale = false;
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

  // ── Staleness & eviction ─────────────────────────────────────────────────

  /// Refresh [lastAccessedAt] to prevent premature eviction.
  void touch() => lastAccessedAt = DateTime.now();

  /// Returns `true` if the cached data is older than [staleTime].
  ///
  /// - Non-[Success] states are always considered stale.
  /// - If [staleTime] is `null`, data is **never** stale unless [markStale]
  ///   was called explicitly.
  bool isStale(Duration? staleTime) {
    if (_forcedStale) return true;
    if (staleTime == null) return false;
    return switch (_state) {
      Success(:final updatedAt) =>
        DateTime.now().difference(updatedAt) > staleTime,
      _ => true,
    };
  }

  /// Mark this entry as stale without pushing any state update to observers.
  ///
  /// Unlike [invalidate], this does **not** transition the state to [Loading]
  /// and does **not** notify active subscribers. The next [QoraClient.fetchQuery] or
  /// [QoraClient.watchQuery] mount that calls [isStale] will see the entry as stale and
  /// trigger a background SWR revalidation.
  void markStale() {
    _forcedStale = true;
    onDebugChange?.call();
  }

  /// Force this entry into [Failure] state, preserving any [previousData].
  ///
  /// Used by [QoraClient.debugSetQueryError] to simulate an error without
  /// knowing the concrete type T at the call site. Because Dart reifies
  /// generics, [T] resolves to the actual type parameter of this entry at
  /// runtime, ensuring [Failure<T>] is type-compatible with the entry's
  /// broadcast stream.
  void setError(Object error) {
    updateState(Failure<T>(error: error, previousData: state.dataOrNull));
  }

  /// Whether [state] can be rebuilt as a `QoraState<T>`: its data and
  /// previous data, when present, are [T].
  @internal
  bool debugAccepts(QoraState<Object?> state) => switch (state) {
        Initial() => true,
        Loading(:final previousData) ||
        Failure(:final previousData) =>
          previousData == null || previousData is T,
        Success(:final data) => data is T,
      };

  /// Replaces the state with [state] rebuilt as a `QoraState<T>`.
  ///
  /// Used by [QoraClient.debugSetQueryState], whose caller only knows
  /// `QoraState<Object?>`. Check [debugAccepts] first: data of another type
  /// fails the casts.
  ///
  /// Unlike [updateState], keeps a pending [markStale]: a debug write is not
  /// a fetch, so it must not cancel the revalidation the app asked for.
  @internal
  void debugSetState(QoraState<Object?> state) {
    final QoraState<T> next = switch (state) {
      Initial() => Initial<T>(),
      Loading(:final previousData) =>
        Loading<T>(previousData: previousData as T?),
      Success(:final data, :final updatedAt) =>
        Success<T>(data: data as T, updatedAt: updatedAt),
      Failure(:final error, :final stackTrace, :final previousData) =>
        Failure<T>(
          error: error,
          stackTrace: stackTrace,
          previousData: previousData as T?,
        ),
    };
    _setState(next, keepForcedStale: true);
  }

  /// Mark this entry as stale by transitioning to [Loading] with the
  /// current data as [previousData], or [Initial] if there is no current data.
  ///
  /// Also emits an event on [invalidations] so that active watchers can
  /// trigger a refetch.
  void invalidate() {
    if (_isDisposed) return;
    final previous = state.dataOrNull;
    // Here, the compiler knows that we are in QueryEntry<T>,
    // therefore Loading is naturally instantiated as Loading<T>.
    updateState(
      previous != null ? Loading<T>(previousData: previous) : Initial<T>(),
    );
    if (!_invalidations.isClosed) _invalidations.add(null);
  }

  /// Emits an event each time [invalidate] is called.
  ///
  /// Unlike [stream], this never fires for fetch-driven state transitions.
  /// Listeners can therefore start a refetch in response without any risk of
  /// a feedback loop (a failing fetch never re-emits an invalidation).
  Stream<void> get invalidations => _invalidations.stream;

  /// Returns `true` when the entry has been idle (no access) longer than
  /// [gcTime] and is safe to garbage-collect.
  bool shouldEvict(Duration gcTime) =>
      DateTime.now().difference(lastAccessedAt) > gcTime;

  // ── Lifecycle ────────────────────────────────────────────────────────────

  /// Whether this entry has been disposed.
  bool get isDisposed => _isDisposed;

  /// Release all resources held by this entry.
  ///
  /// Cancels [refetchTimer] and [gcTimer], closes the internal stream
  /// controller. The entry **must not** be used after calling [dispose].
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    onDebugChange = null;
    refetchTimer?.cancel();
    gcTimer?.cancel();
    _controller.close();
    _invalidations.close();
  }
}
