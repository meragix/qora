import 'package:flutter/material.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// Counter on the [QoraFab]: the number of fetches running in [client].
///
/// Fed by [QoraClient.fetchingCountStream], so it costs nothing while no
/// fetch runs and needs no panel state. Hidden at zero and without client.
class FabBadge extends StatelessWidget {
  const FabBadge({super.key, required this.client});

  final QoraClient client;

  @override
  Widget build(BuildContext context) {
    final colors = DevtoolsTheme.of(context).colors;
    return StreamBuilder<int>(
      initialData: client.isFetchingCount,
      stream: client.fetchingCountStream,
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
