import 'package:flutter/widgets.dart';

/// Hands one panel object (a controller, a notifier, the clock) to the
/// widgets below it.
///
/// Widgets that read it with [PanelScopeContext.watchPanel] rebuild when it
/// notifies; [PanelScopeContext.readPanel] reads it without listening, for
/// callbacks. The panel nests one scope per object.
class PanelScope<T extends Listenable> extends InheritedNotifier<T> {
  /// Provides [notifier] to [child].
  const PanelScope({
    super.key,
    required T super.notifier,
    required super.child,
  });
}

/// Reads the objects provided by [PanelScope].
extension PanelScopeContext on BuildContext {
  /// The [T] of the nearest [PanelScope]; this widget rebuilds when it
  /// notifies.
  T watchPanel<T extends Listenable>() =>
      _notifier<T>(dependOnInheritedWidgetOfExactType<PanelScope<T>>());

  /// The [T] of the nearest [PanelScope], without rebuilding on change.
  T readPanel<T extends Listenable>() =>
      _notifier<T>(getInheritedWidgetOfExactType<PanelScope<T>>());

  T _notifier<T extends Listenable>(PanelScope<T>? scope) {
    final notifier = scope?.notifier;
    assert(notifier != null, 'No PanelScope<$T> above this widget.');
    return notifier!;
  }
}
