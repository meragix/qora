import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

/// Keyboard shortcuts of the panel: Escape closes it, `/` focuses the query
/// search.
///
/// Takes focus when the panel opens, so the shortcuts work without a click
/// first; closing the panel hands focus back to what the app had focused.
/// Focus the app requests later, such as an autofocused field at startup
/// with `initialIsOpen`, wins.
/// Handlers deeper in the panel see Escape first: the value editor cancels
/// the edit and the data tree clears its selection before the panel closes.
class PanelShortcuts extends StatefulWidget {
  /// Wraps the panel content in [child].
  const PanelShortcuts({
    super.key,
    required this.onClose,
    required this.search,
    required this.child,
  });

  /// Called on Escape.
  final VoidCallback onClose;

  /// Receives `/`.
  final QuerySearchFocus search;

  /// The panel content.
  final Widget child;

  @override
  State<PanelShortcuts> createState() => _PanelShortcutsState();
}

class _PanelShortcutsState extends State<PanelShortcuts> {
  final _scope = FocusScopeNode(debugLabel: 'Qora panel');

  @override
  void initState() {
    super.initState();
    // Not autofocus: it yields to any focus the app already has, which is
    // nearly always the case.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scope.requestFocus();
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): _CloseIntent(),
        CharacterActivator('/'): _SearchIntent(),
      },
      child: Actions(
        actions: {
          _CloseIntent: CallbackAction<_CloseIntent>(
            onInvoke: (_) {
              widget.onClose();
              return null;
            },
          ),
          _SearchIntent: _SearchAction(widget.search),
        },
        child: FocusScope(node: _scope, child: widget.child),
      ),
    );
  }
}

class _CloseIntent extends Intent {
  const _CloseIntent();
}

class _SearchIntent extends Intent {
  const _SearchIntent();
}

class _SearchAction extends Action<_SearchIntent> {
  _SearchAction(this._search);

  final QuerySearchFocus _search;

  // A slash typed in a text field is text, not a shortcut: disabled, the
  // key goes on to the field.
  @override
  bool isEnabled(_SearchIntent intent) {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) return true;
    return focused.widget is! EditableText &&
        focused.findAncestorWidgetOfExactType<EditableText>() == null;
  }

  @override
  Object? invoke(_SearchIntent intent) {
    _search.request();
    return null;
  }
}
