import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/shell/launcher/fab_badge.dart';
import 'package:qora_devtools_overlay/src/shell/shell_geometry.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_shadows.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// Floating button that opens the panel, with a [FabBadge] counting the
/// running fetches.
///
/// It can be dragged anywhere and snaps to the nearest side edge on release,
/// inside the safe area, so it never sits on the app's own buttons for
/// long. The position lives in [ShellSettings], for the life of the overlay.
class QoraFab extends StatefulWidget {
  const QoraFab({
    super.key,
    required this.onTap,
    required this.fetchingCount,
    required this.fetchingCounts,
    required this.settings,
  });

  final VoidCallback onTap;

  /// Running fetches when the launcher is built, for the badge.
  final int fetchingCount;

  /// Running fetches on every change, for the badge.
  final Stream<int> fetchingCounts;

  /// Where the launcher sits.
  final ShellSettings settings;

  @override
  State<QoraFab> createState() => _QoraFabState();
}

class _QoraFabState extends State<QoraFab> {
  /// Top left corner while dragged; null at rest.
  Offset? _drag;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final area = Size(
      media.size.width,
      media.size.height - media.viewInsets.bottom,
    );
    final settings = widget.settings;
    final rest = launcherOffset(
      area: area,
      safe: media.padding,
      right: settings.launcherRight,
      top: settings.launcherTop,
    );
    final at = _drag ?? rest;
    final colors = DevtoolsTheme.of(context).colors;

    return AnimatedPositioned(
      left: at.dx,
      top: at.dy,
      duration:
          _drag != null ? Duration.zero : const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      child: Semantics(
        button: true,
        label: 'Open Qora DevTools',
        child: GestureDetector(
          onTap: widget.onTap,
          onPanStart: (_) => setState(() => _drag = rest),
          onPanUpdate: (d) => setState(() => _drag = _drag! + d.delta),
          onPanEnd: (_) {
            final drop = _drag!;
            setState(() => _drag = null);
            settings.placeLauncher(
              right: drop.dx + launcherSize / 2 > area.width / 2,
              top: drop.dy,
            );
          },
          child: SizedBox(
            width: launcherSize,
            height: launcherSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: launcherSize,
                  height: launcherSize,
                  decoration: BoxDecoration(
                    color: colors.accent,
                    shape: BoxShape.circle,
                    boxShadow: DevtoolsShadows.fab(colors),
                  ),
                  child: Center(
                    child: Text(
                      'Q',
                      style: TextStyle(
                        color: colors.onAccent,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                FabBadge(
                  initialCount: widget.fetchingCount,
                  counts: widget.fetchingCounts,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
