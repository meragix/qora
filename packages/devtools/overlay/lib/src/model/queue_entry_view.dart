import 'package:flutter/foundation.dart';

/// Where a queued call is, as the queue reports it.
enum QueueEntryStatus {
  /// Waiting for its turn, for the network, or for its next retry.
  queued,

  /// Its request is in flight.
  sending,

  /// Behind a [blocked] call of the same scope; not sent.
  held,

  /// Waits for the app to retry or discard it: it failed for good at the
  /// head of its scope, or an earlier call of the scope was discarded.
  blocked,

  /// Failed for good without a scope; waits for the app to retry or
  /// discard it.
  failed,
}

/// One call waiting in the mutation queue.
@immutable
class QueueEntryView {
  /// Describes a queued call.
  const QueueEntryView({
    required this.mutationId,
    required this.key,
    required this.status,
    required this.enqueuedAt,
    required this.attempts,
    this.scope,
    this.variables,
    this.lastError,
  });

  /// The call id.
  final String mutationId;

  /// The registered mutation key.
  final String key;

  /// Where the call is.
  final QueueEntryStatus status;

  /// The lane of the call, or `null` for the global lane.
  final String? scope;

  /// The variables of the call.
  final Object? variables;

  /// When the call was queued.
  final DateTime enqueuedAt;

  /// Attempts made so far.
  final int attempts;

  /// The error of the last failed attempt.
  final Object? lastError;
}
