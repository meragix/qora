import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/model/queue_entry_view.dart';

/// The calls of a [MutationQueue], as overlay entries.
///
/// Reads the queue itself, not tracker events: what the Queue tab shows is
/// what the queue holds, including calls restored by
/// `PersistQoraClient.hydrate()` before the overlay was mounted.
class QueueSource {
  /// Reads [queue].
  QueueSource(this._queue);

  final MutationQueue _queue;

  /// The queued calls, in the order they were made.
  List<QueueEntryView> get entries => _views(_queue.entries);

  /// Emits the calls on every change of the queue.
  Stream<List<QueueEntryView>> get changes => _queue.entriesStream.map(_views);

  static List<QueueEntryView> _views(List<QueuedMutation> entries) =>
      List.unmodifiable(entries.map(queueEntryViewOf));
}

/// The overlay entry for [e].
QueueEntryView queueEntryViewOf(QueuedMutation e) => QueueEntryView(
      mutationId: e.mutationId,
      key: e.key,
      status: switch (e.status) {
        QueuedMutationStatus.queued => QueueEntryStatus.queued,
        QueuedMutationStatus.sending => QueueEntryStatus.sending,
        QueuedMutationStatus.held => QueueEntryStatus.held,
        QueuedMutationStatus.blocked => QueueEntryStatus.blocked,
        QueuedMutationStatus.failed => QueueEntryStatus.failed,
      },
      scope: e.scope,
      variables: e.variables,
      enqueuedAt: e.enqueuedAt,
      attempts: e.attempts,
      lastError: e.lastError,
    );
