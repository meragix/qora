import 'package:flutter/painting.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// Shadows of the overlay, built from the theme so a light theme gets a
/// lighter shadow.
abstract final class DevtoolsShadows {
  /// The panel shadow.
  static List<BoxShadow> panel(DevtoolsColorTokens colors) => [
        BoxShadow(
          color: colors.shadow,
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  /// The launcher shadow: half the panel shadow, since the button is small.
  static List<BoxShadow> fab(DevtoolsColorTokens colors) => [
        BoxShadow(
          color: colors.shadow.withValues(alpha: colors.shadow.a / 2),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
      ];
}
