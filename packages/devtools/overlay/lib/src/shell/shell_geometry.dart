import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The screen edge a docked panel is attached to (screens of 600 dp and up).
enum PanelDock { bottom, top, left, right }

/// Heights a phone sheet settles at, as fractions of the height it may use.
const sheetSnaps = [0.4, 0.7, 1.0];

/// A sheet released below this fraction closes.
const sheetDismissFraction = 0.25;

/// Fling speed, in sheet heights per second, that moves to the next snap
/// point instead of the nearest one.
const _flingVelocity = 1.5;

/// Smallest docked panel, in logical pixels along the dock axis.
const minDockedExtent = 240.0;

/// Strip of the app a docked panel always leaves visible, so the app stays
/// reachable at the largest size.
const _appStrip = 48.0;

/// Launcher diameter.
const launcherSize = 44.0;

/// Gap between the launcher and the screen edge it snaps to.
const launcherMargin = 16.0;

/// Where a sheet released at [fraction] settles, or `null` when it closes.
///
/// [velocity] is in sheet heights per second, positive when the sheet grows.
/// A fling moves to the next snap point in its direction; a slow release
/// goes to the nearest one.
double? settleSheet(double fraction, {double velocity = 0}) {
  if (velocity >= _flingVelocity) {
    return sheetSnaps.firstWhere(
      (s) => s > fraction + 0.01,
      orElse: () => sheetSnaps.last,
    );
  }
  if (velocity <= -_flingVelocity) {
    for (final s in sheetSnaps.reversed) {
      if (s < fraction - 0.01) return s;
    }
    return null;
  }
  if (fraction < sheetDismissFraction) return null;
  return sheetSnaps.reduce(
    (a, b) => (a - fraction).abs() <= (b - fraction).abs() ? a : b,
  );
}

/// Length of the screen axis a panel docked to [dock] grows along.
double dockAxis(PanelDock dock, Size area) => switch (dock) {
      PanelDock.bottom || PanelDock.top => area.height,
      PanelDock.left || PanelDock.right => area.width,
    };

/// Largest extent a panel docked to [dock] can take in [area].
double maxDockedExtent(PanelDock dock, Size area) =>
    (dockAxis(dock, area) - _appStrip).clamp(minDockedExtent, double.infinity);

/// Extent of a panel docked to [dock] before the user resizes it.
double defaultDockedExtent(PanelDock dock, Size area) => switch (dock) {
      PanelDock.bottom || PanelDock.top => area.height * 0.6,
      PanelDock.left || PanelDock.right => (area.width * 0.4).clamp(360, 720),
    };

/// [extent], or the default when null, kept between the smallest panel and
/// [maxDockedExtent].
double clampDockedExtent(PanelDock dock, Size area, double? extent) =>
    (extent ?? defaultDockedExtent(dock, area))
        .clamp(minDockedExtent, maxDockedExtent(dock, area));

/// Rect of a panel docked to [dock] inside [area] (the screen above the
/// keyboard).
Rect dockedRect(PanelDock dock, Size area, double? extent) {
  final e = clampDockedExtent(dock, area, extent);
  return switch (dock) {
    PanelDock.bottom =>
      Rect.fromLTRB(0, area.height - e, area.width, area.height),
    PanelDock.top => Rect.fromLTRB(0, 0, area.width, e),
    PanelDock.left => Rect.fromLTRB(0, 0, e, area.height),
    PanelDock.right =>
      Rect.fromLTRB(area.width - e, 0, area.width, area.height),
  };
}

/// Rect of a phone sheet at [fraction] inside [area]. A full sheet stops
/// below the status bar ([safeTop]).
Rect sheetRect(Size area, double safeTop, double fraction) {
  final height = (area.height - safeTop) * fraction.clamp(0.0, 1.0);
  return Rect.fromLTRB(0, area.height - height, area.width, area.height);
}

/// Safe area padding a panel at [rect] needs: the side padding of each
/// screen edge it touches.
EdgeInsets panelSafePadding(Rect rect, Size area, EdgeInsets safe) =>
    EdgeInsets.fromLTRB(
      rect.left <= 0 ? safe.left : 0,
      rect.top <= 0 ? safe.top : 0,
      rect.right >= area.width ? safe.right : 0,
      rect.bottom >= area.height ? safe.bottom : 0,
    );

/// Top left corner of the launcher on the [right] or left edge, at [top] or
/// near the bottom when null, kept inside the safe area of [area].
Offset launcherOffset({
  required Size area,
  required EdgeInsets safe,
  required bool right,
  double? top,
}) {
  final x = right
      ? area.width - safe.right - launcherMargin - launcherSize
      : safe.left + launcherMargin;
  final minY = safe.top + launcherMargin;
  final maxY = area.height - safe.bottom - launcherMargin - launcherSize;
  final y = (top ?? maxY - 8).clamp(minY, maxY < minY ? minY : maxY);
  return Offset(x, y);
}

/// Shell state kept for the life of the overlay, in memory, so closing and
/// reopening the panel keeps its place, size and launcher position.
class ShellSettings extends ChangeNotifier {
  PanelDock _dock = PanelDock.bottom;
  double? _dockedExtent;
  double _sheetFraction = 0.7;
  bool _launcherRight = true;
  double? _launcherTop;

  /// Edge of the docked panel on large screens.
  PanelDock get dock => _dock;
  set dock(PanelDock value) {
    if (value == _dock) return;
    _dock = value;
    // An extent along one axis means nothing along the other.
    _dockedExtent = null;
    notifyListeners();
  }

  /// Docked panel size along the dock axis; null until the user resizes it.
  double? get dockedExtent => _dockedExtent;
  set dockedExtent(double? value) {
    if (value == _dockedExtent) return;
    _dockedExtent = value;
    notifyListeners();
  }

  /// Phone sheet height, as a fraction of the height it may use.
  double get sheetFraction => _sheetFraction;
  set sheetFraction(double value) {
    if (value == _sheetFraction) return;
    _sheetFraction = value;
    notifyListeners();
  }

  /// Whether the launcher sits on the right edge.
  bool get launcherRight => _launcherRight;

  /// Launcher distance from the top; null for the default, near the bottom.
  double? get launcherTop => _launcherTop;

  /// Moves the launcher to an edge.
  void placeLauncher({required bool right, required double top}) {
    _launcherRight = right;
    _launcherTop = top;
    notifyListeners();
  }
}
