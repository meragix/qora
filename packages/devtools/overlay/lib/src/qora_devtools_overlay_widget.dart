import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutation_inspector_notifier.dart';
import 'package:qora_devtools_overlay/src/features/queue/mutation_queue_notifier.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutations_notifier.dart';
import 'package:qora_devtools_overlay/src/features/timeline/timeline_notifier.dart';
import 'package:qora_devtools_overlay/src/source/panel_clock.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_controller.dart';
import 'package:qora_devtools_overlay/src/features/settings/devtools_settings.dart';
import 'package:qora_devtools_overlay/src/source/timeline_recorder.dart';
import 'package:qora_devtools_overlay/src/shell/launcher/qora_fab.dart';
import 'package:qora_devtools_overlay/src/shell/qora_panel.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/shell/shell_geometry.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// The Qora DevTools overlay: a floating button over [child] that opens a
/// panel with the queries, mutations, queue and timeline of [client].
///
/// ```dart
/// runApp(
///   QoraDevtoolsOverlay(
///     client: client,
///     child: const MyApp(),
///   ),
/// );
/// ```
///
/// The Queries tab reads the cache of [client], so it shows what the cache
/// holds, including queries set with `setQueryData`, seeded from
/// `initialData`, failed or infinite. The overlay attaches its own tracker with
/// [QoraClient.addTracker] for the timeline and the mutations, next to any
/// tracker already installed, and detaches it when removed from the tree.
///
/// Outside debug builds it returns [child] and attaches nothing, so the
/// compiler drops the overlay from release builds.
class QoraDevtoolsOverlay extends StatelessWidget {
  /// Shows the overlay over [child] for [client].
  const QoraDevtoolsOverlay({
    super.key,
    required this.client,
    required this.child,
    this.initialIsOpen = false,
  });

  /// The client whose cache, mutations and queue the panel shows.
  final QoraClient client;

  /// The app.
  final Widget child;

  /// Whether the panel is open on the first frame.
  final bool initialIsOpen;

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return child;
    return _DevtoolsHost(
      client: client,
      initialIsOpen: initialIsOpen,
      child: child,
    );
  }
}

/// Mounts the launcher and, while open, the panel. Owns the recorder it
/// attaches to the client with [QoraClient.addTracker].
class _DevtoolsHost extends StatefulWidget {
  const _DevtoolsHost({
    required this.client,
    required this.child,
    required this.initialIsOpen,
  });

  final QoraClient client;
  final Widget child;
  final bool initialIsOpen;

  @override
  State<_DevtoolsHost> createState() => _DevtoolsHostState();
}

class _DevtoolsHostState extends State<_DevtoolsHost> {
  late TimelineRecorder _recorder;
  late bool _panelOpen = widget.initialIsOpen;

  // Outlives the panel so it reopens where and as large as it was left.
  final _shell = ShellSettings();
  final _settings = DevtoolsSettings();

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(_DevtoolsHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) {
      _detach(oldWidget.client);
      _attach();
    }
  }

  void _attach() {
    _recorder = TimelineRecorder();
    widget.client.addTracker(_recorder);
  }

  void _detach(QoraClient client) {
    client.removeTracker(_recorder);
    _recorder.dispose();
  }

  @override
  void dispose() {
    _detach(widget.client);
    _shell.dispose();
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          widget.child,
          if (_panelOpen)
            _Themed(
              settings: _settings,
              child: _PanelScope(
                // A new client rebuilds the panel state on it.
                key: ValueKey((widget.client, _recorder)),
                client: widget.client,
                recorder: _recorder,
                child: QoraPanel(
                  settings: _shell,
                  onClose: () => setState(() => _panelOpen = false),
                ),
              ),
            )
          else
            _Themed(
              settings: _settings,
              child: QoraFab(
                client: widget.client,
                settings: _shell,
                onTap: () => setState(() => _panelOpen = true),
              ),
            ),
        ],
      ),
    );
  }
}

/// Provides [settings] below it and applies its theme preference.
class _Themed extends StatelessWidget {
  const _Themed({required this.settings, required this.child});

  final DevtoolsSettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) => PanelScope<DevtoolsSettings>(
        notifier: settings,
        child: Builder(
          builder: (context) => DevtoolsTheme.resolve(
            preference: context.watchPanel<DevtoolsSettings>().theme,
            child: child,
          ),
        ),
      );
}

/// Creates the panel state when the panel opens and disposes it when it
/// closes. Only the recorder outlives it.
class _PanelScope extends StatefulWidget {
  const _PanelScope({
    super.key,
    required this.client,
    required this.recorder,
    required this.child,
  });

  final QoraClient client;
  final TimelineRecorder recorder;
  final Widget child;

  @override
  State<_PanelScope> createState() => _PanelScopeState();
}

class _PanelScopeState extends State<_PanelScope> {
  late final QueriesController _queries;
  late final MutationsNotifier _mutations;
  late final MutationInspectorNotifier _mutationInspector;
  late final TimelineNotifier _timeline;
  late final MutationQueueNotifier _queue;
  late final PanelClock _clock;

  @override
  void initState() {
    super.initState();
    final client = widget.client;
    _queries = QueriesController(client);
    _mutations = MutationsNotifier(widget.recorder);
    _mutationInspector = MutationInspectorNotifier(widget.recorder);
    _timeline = TimelineNotifier(widget.recorder);
    _queue = MutationQueueNotifier(client.mutationQueue);
    _clock = PanelClock();
  }

  @override
  void dispose() {
    _queries.dispose();
    _mutations.dispose();
    _mutationInspector.dispose();
    _timeline.dispose();
    _queue.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PanelScope<QueriesController>(
      notifier: _queries,
      child: PanelScope<MutationsNotifier>(
        notifier: _mutations,
        child: PanelScope<MutationInspectorNotifier>(
          notifier: _mutationInspector,
          child: PanelScope<TimelineNotifier>(
            notifier: _timeline,
            child: PanelScope<MutationQueueNotifier>(
              notifier: _queue,
              child: PanelScope<PanelClock>(
                notifier: _clock,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
