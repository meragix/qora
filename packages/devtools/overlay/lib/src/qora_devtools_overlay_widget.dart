import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/data/overlay_tracker.dart';
import 'package:qora_devtools_overlay/src/domain/mutation_inspector_notifier.dart';
import 'package:qora_devtools_overlay/src/domain/mutation_queue_notifier.dart';
import 'package:qora_devtools_overlay/src/domain/mutations_notifier.dart';
import 'package:qora_devtools_overlay/src/domain/timeline_notifier.dart';
import 'package:qora_devtools_overlay/src/source/panel_clock.dart';
import 'package:qora_devtools_overlay/src/source/queries_controller.dart';
import 'package:qora_devtools_overlay/src/source/timeline_recorder.dart';
import 'package:qora_devtools_overlay/src/ui/fab/qora_fab.dart';
import 'package:qora_devtools_overlay/src/ui/panel/layout/qora_panel.dart';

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
    return DevtoolsHost(
      client: client,
      initialIsOpen: initialIsOpen,
      child: child,
    );
  }
}

/// Former entry point, kept for one minor version.
///
/// It needs an [OverlayTracker] installed in the client by hand. Without
/// [client], only the Mutations and Timeline tabs work: the Queries tab now
/// reads the cache, which takes the client.
@Deprecated(
  'Use QoraDevtoolsOverlay(client: client, child: app) and remove the '
  'OverlayTracker from QoraClient. QoraInspector will be removed in 0.6.0.',
)
class QoraInspector extends StatelessWidget {
  /// Shows the overlay over [child], fed by [tracker].
  const QoraInspector({
    super.key,
    required this.child,
    required this.tracker,
    this.client,
  });

  /// The app.
  final Widget child;

  /// The tracker installed in the client of this app.
  // ignore: deprecated_member_use_from_same_package
  final OverlayTracker tracker;

  /// The client of the app. Required for the Queries and Queue tabs and
  /// for the query actions.
  final QoraClient? client;

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return child;
    return DevtoolsHost(client: client, recorder: tracker, child: child);
  }
}

/// Mounts the launcher and, while open, the panel. Shared by
/// [QoraDevtoolsOverlay] and [QoraInspector].
@visibleForTesting
class DevtoolsHost extends StatefulWidget {
  /// Hosts the overlay for [client].
  ///
  /// With a [recorder], it is used as is: the caller installed it in the
  /// client. Without one, the host creates a recorder and attaches it with
  /// [QoraClient.addTracker].
  const DevtoolsHost({
    super.key,
    required this.client,
    required this.child,
    this.recorder,
    this.initialIsOpen = false,
  });

  /// The client shown, or `null` (deprecated [QoraInspector] without it).
  final QoraClient? client;

  /// The app.
  final Widget child;

  /// A recorder already installed in the client.
  final TimelineRecorder? recorder;

  /// Whether the panel is open on the first frame.
  final bool initialIsOpen;

  @override
  State<DevtoolsHost> createState() => _DevtoolsHostState();
}

class _DevtoolsHostState extends State<DevtoolsHost> {
  late TimelineRecorder _recorder;
  bool _ownsRecorder = false;
  late bool _panelOpen = widget.initialIsOpen;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(DevtoolsHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client ||
        oldWidget.recorder != widget.recorder) {
      _detach(oldWidget.client);
      _attach();
    }
  }

  void _attach() {
    final external = widget.recorder;
    if (external != null) {
      _recorder = external;
      _ownsRecorder = false;
      return;
    }
    _recorder = TimelineRecorder();
    _ownsRecorder = true;
    widget.client?.addTracker(_recorder);
  }

  void _detach(QoraClient? client) {
    if (!_ownsRecorder) return;
    client?.removeTracker(_recorder);
    _recorder.dispose();
  }

  @override
  void dispose() {
    _detach(widget.client);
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
            _PanelScope(
              // A new client or recorder rebuilds the panel state on it.
              key: ValueKey((widget.client, _recorder)),
              client: widget.client,
              recorder: _recorder,
              child: QoraPanel(
                onClose: () => setState(() => _panelOpen = false),
              ),
            )
          else
            QoraFab(
              client: widget.client,
              onTap: () => setState(() => _panelOpen = true),
            ),
        ],
      ),
    );
  }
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

  final QoraClient? client;
  final TimelineRecorder recorder;
  final Widget child;

  @override
  State<_PanelScope> createState() => _PanelScopeState();
}

class _PanelScopeState extends State<_PanelScope> {
  late final QueriesController? _queries;
  late final MutationsNotifier _mutations;
  late final MutationInspectorNotifier _mutationInspector;
  late final TimelineNotifier _timeline;
  late final MutationQueueNotifier _queue;
  late final PanelClock _clock;

  @override
  void initState() {
    super.initState();
    final client = widget.client;
    _queries = client == null ? null : QueriesController(client);
    _mutations = MutationsNotifier(widget.recorder);
    _mutationInspector = MutationInspectorNotifier(widget.recorder);
    _timeline = TimelineNotifier(widget.recorder);
    _queue = MutationQueueNotifier(client?.mutationQueue);
    _clock = PanelClock();
  }

  @override
  void dispose() {
    _queries?.dispose();
    _mutations.dispose();
    _mutationInspector.dispose();
    _timeline.dispose();
    _queue.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final queries = _queries;
    return MultiProvider(
      providers: [
        Provider<QoraClient?>.value(value: widget.client),
        if (queries != null) ChangeNotifierProvider.value(value: queries),
        ChangeNotifierProvider.value(value: _mutations),
        ChangeNotifierProvider.value(value: _mutationInspector),
        ChangeNotifierProvider.value(value: _timeline),
        ChangeNotifierProvider.value(value: _queue),
        ChangeNotifierProvider.value(value: _clock),
      ],
      child: widget.child,
    );
  }
}
