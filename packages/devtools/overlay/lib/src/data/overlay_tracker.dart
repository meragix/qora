import 'package:qora_devtools_overlay/src/source/timeline_recorder.dart';

/// Former tracker of the overlay, kept for one minor version.
///
/// It now records only the timeline and the mutations, without serializing
/// data; the Queries tab reads the cache instead. `QoraDevtoolsOverlay`
/// attaches its own tracker, so the client needs none.
@Deprecated(
  'Use QoraDevtoolsOverlay(client: client, child: app) and remove this '
  'tracker from QoraClient. OverlayTracker will be removed in 0.6.0.',
)
class OverlayTracker extends TimelineRecorder {
  /// Creates a tracker for the deprecated `QoraInspector`.
  OverlayTracker();
}
