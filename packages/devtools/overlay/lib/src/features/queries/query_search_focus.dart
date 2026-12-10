import 'package:flutter/widgets.dart';

/// Asks the panel to show the Queries list and focus its search field.
///
/// The panel body and the list tabs listen to bring the field on screen;
/// the field takes [node].
class QuerySearchFocus extends ChangeNotifier {
  /// The focus node of the query search field.
  final node = FocusNode(debugLabel: 'Query search');

  bool _disposed = false;

  /// Shows the Queries list and focuses the search field once it is on
  /// screen, which can take a frame or two after a tab or screen change.
  /// Gives up after a few frames when the field is not shown (an empty
  /// cache): a request left pending would grab focus much later.
  void request() {
    notifyListeners();
    _focusWhenShown(4);
  }

  void _focusWhenShown(int framesLeft) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      // requestFocus on a detached node would wait for the field to mount
      // again, so only a mounted field is asked.
      if (node.context?.mounted ?? false) {
        node.requestFocus();
      } else if (framesLeft > 0) {
        _focusWhenShown(framesLeft - 1);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _disposed = true;
    node.dispose();
    super.dispose();
  }
}
