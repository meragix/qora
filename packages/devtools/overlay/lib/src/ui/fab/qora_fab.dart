import 'package:flutter/material.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/ui/fab/fab_badge.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_theme.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_shadows.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_spacing.dart';

/// Floating action button that opens the Qora DevTools overlay panel.
///
/// Positioned in the bottom-right corner of the screen. Shows a [FabBadge]
/// with the number of fetches running.
class QoraFab extends StatelessWidget {
  final VoidCallback onTap;

  /// The client whose running fetches the badge counts.
  final QoraClient client;

  const QoraFab({super.key, required this.onTap, required this.client});

  @override
  Widget build(BuildContext context) {
    final colors = DevtoolsTheme.of(context).colors;
    return Positioned(
      bottom: DevtoolsSpacing.xxl,
      right: DevtoolsSpacing.lg,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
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
              FabBadge(client: client),
            ],
          ),
        ),
      ),
    );
  }
}
