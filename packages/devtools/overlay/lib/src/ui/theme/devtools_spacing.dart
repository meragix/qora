import 'package:flutter/material.dart';

/// DevTools spacing scale.
///
/// Based on a 4px grid system.
/// Widgets should use these tokens instead of raw EdgeInsets / sizes.
class DevtoolsSpacing {
  DevtoolsSpacing._();

  // Base units
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;

  // Layout paddings
  static const double panelPadding = 12;
  static const double panelHeaderHeight = 44;
  static const double sectionPadding = 8;

  // Row sizes
  static const double rowHeight = 36;
  static const double rowPaddingHorizontal = 12;
  static const double rowPaddingVertical = 6;

  // Icon spacing
  static const double iconGap = 8;

  // Search bar
  static const double searchBarHeight = 38;
  static const double searchBarPadding = 12;

  // Tabs
  static const double tabHeight = 36;

  // Borders
  static const double borderWidth = 1;

  // Scrollbars
  static const double scrollbarWidth = 6;

  /// Whether the pointer on [platform] is a finger rather than a mouse.
  static bool isTouch(TargetPlatform platform) => switch (platform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.fuchsia =>
          true,
        _ => false,
      };

  /// Smallest side of anything tappable on [platform]: Material's 48 dp
  /// where the pointer is a finger, 28 px where it is a mouse, so the panel
  /// stays dense on desktop.
  static double tapTarget(TargetPlatform platform) =>
      isTouch(platform) ? kMinInteractiveDimension : 28;
}

/// [DevtoolsSpacing.tapTarget] and [DevtoolsSpacing.isTouch] for the
/// platform of the theme.
extension TapTargetContext on BuildContext {
  /// Smallest side of anything tappable here.
  double get tapTarget => DevtoolsSpacing.tapTarget(Theme.of(this).platform);

  /// Whether the pointer here is a finger rather than a mouse.
  bool get isTouch => DevtoolsSpacing.isTouch(Theme.of(this).platform);
}
