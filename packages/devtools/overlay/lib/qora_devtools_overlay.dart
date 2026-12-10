/// Qora DevTools overlay: an in-app debug panel for Qora.
///
/// Wrap the app with [QoraDevtoolsOverlay]: a floating button opens a panel
/// with the queries, mutations, queue and timeline of the client. Outside
/// debug builds the widget returns the app and the compiler drops the
/// overlay.
///
/// ```dart
/// runApp(
///   QoraDevtoolsOverlay(
///     client: client,
///     child: const MyApp(),
///   ),
/// );
/// ```
library;

export 'src/data/overlay_tracker.dart' show OverlayTracker;
export 'src/qora_devtools_overlay_widget.dart'
    show QoraDevtoolsOverlay, QoraInspector;
