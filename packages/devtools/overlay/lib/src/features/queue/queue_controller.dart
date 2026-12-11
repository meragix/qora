import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:qora_devtools_overlay/src/model/queue_entry_view.dart';
import 'package:qora_devtools_overlay/src/source/queue_source.dart';

/// The Queue tab state: the calls waiting in the mutation queue, and the
/// one selected for the inspector.
class QueueController extends ChangeNotifier {
  /// Watches the queue through [source].
  QueueController(QueueSource source) {
    _entries = source.entries;
    _sub = source.changes.listen((entries) {
      _entries = entries;
      notifyListeners();
    });
  }

  late final StreamSubscription<List<QueueEntryView>> _sub;
  List<QueueEntryView> _entries = const [];
  String? _selectedId;

  /// The queued calls, in the order they were made.
  List<QueueEntryView> get entries => _entries;

  /// The `mutationId` of the selected call.
  String? get selectedId => _selectedId;

  /// The selected call, or `null` when none is selected or it left the
  /// queue (sent, or discarded by the app).
  QueueEntryView? get selected {
    final id = _selectedId;
    if (id == null) return null;
    for (final e in _entries) {
      if (e.mutationId == id) return e;
    }
    return null;
  }

  /// Selects [entry] for the inspector.
  void select(QueueEntryView entry) {
    _selectedId = entry.mutationId;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
