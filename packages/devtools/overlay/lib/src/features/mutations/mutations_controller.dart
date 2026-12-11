import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:qora_devtools_overlay/src/model/mutation_view.dart';
import 'package:qora_devtools_overlay/src/source/timeline_recorder.dart';

/// The Mutations tab state: the calls the recorder kept, and the one
/// selected for the inspector.
///
/// The selection follows its call as it settles, and is lost when the call
/// leaves the recorder's history.
class MutationsController extends ChangeNotifier {
  /// Shows the calls of [recorder].
  MutationsController(this._recorder) {
    _sub = _recorder.onMutation.listen((_) => notifyListeners());
  }

  final TimelineRecorder _recorder;
  late final StreamSubscription<MutationView> _sub;
  String? _selectedId;

  /// The recorded calls, oldest first.
  List<MutationView> get mutations => _recorder.mutations;

  /// The id of the selected call.
  String? get selectedId => _selectedId;

  /// The selected call as it is now, or `null`.
  MutationView? get selected {
    final id = _selectedId;
    return id == null ? null : _recorder.mutation(id);
  }

  /// Selects [call] for the inspector.
  void select(MutationView call) {
    _selectedId = call.id;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
