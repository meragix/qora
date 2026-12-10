import 'package:flutter/foundation.dart';

/// Where a mutation call is.
enum MutationOutcome {
  /// Started, not settled.
  pending,

  /// Settled with a result.
  success,

  /// Settled with an error.
  error,
}

/// The latest call of a mutation, from its start to its result.
@immutable
class MutationView {
  /// A call that started at [startedAt].
  const MutationView({
    required this.id,
    required this.key,
    required this.startedAt,
    this.outcome = MutationOutcome.pending,
    this.variables,
    this.result,
    this.settledAt,
    this.startSeen = true,
  });

  /// The mutation id: the id of the mutation controller, shared by all its
  /// calls.
  final String id;

  /// The key the tracker reported; empty when unknown.
  final String key;

  /// Pending, success or error.
  final MutationOutcome outcome;

  /// The variables of the call.
  final Object? variables;

  /// The returned data on success, the error on failure.
  final Object? result;

  /// When the call started.
  final DateTime startedAt;

  /// When it settled, or `null` while pending.
  final DateTime? settledAt;

  /// Whether the start was recorded. A call first seen settled (started
  /// before the recorder was attached, failed in `onMutate`, or optimistic
  /// offline) has its settle time as [startedAt], and no [elapsed].
  final bool startSeen;

  /// The data on success.
  Object? get data => outcome == MutationOutcome.success ? result : null;

  /// The error on failure.
  Object? get error => outcome == MutationOutcome.error ? result : null;

  /// Time from start to result, or `null` while pending.
  Duration? get elapsed => startSeen ? settledAt?.difference(startedAt) : null;

  /// This call settled at [at] with [result].
  MutationView settle({
    required bool success,
    required Object? result,
    required DateTime at,
  }) =>
      MutationView(
        id: id,
        key: key,
        startedAt: startedAt,
        outcome: success ? MutationOutcome.success : MutationOutcome.error,
        variables: variables,
        result: result,
        settledAt: at,
        startSeen: startSeen,
      );
}
