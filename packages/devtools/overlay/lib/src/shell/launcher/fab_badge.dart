import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/shell/launcher/qora_fab.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// Counter on the [QoraFab]: the number of fetches running.
///
/// Fed by the client's fetching count stream, so it costs nothing while no
/// fetch runs and needs no panel state. Hidden at zero.
class FabBadge extends StatelessWidget {
  const FabBadge({
    super.key,
    required this.initialCount,
    required this.counts,
  });

  /// The count when the badge is first built.
  final int initialCount;

  /// The count on every change.
  final Stream<int> counts;

  @override
  Widget build(BuildContext context) {
    final colors = DevtoolsTheme.of(context).colors;
    return StreamBuilder<int>(
      initialData: initialCount,
      stream: counts,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        if (count == 0) return const SizedBox.shrink();
        return Positioned(
          top: 0,
          right: 0,
          child: Container(
            width: DevtoolsSpacing.lg,
            height: DevtoolsSpacing.lg,
            decoration: BoxDecoration(
              color: colors.statusFetching,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$count',
                style: TextStyle(
                  color: colors.onAccent,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
