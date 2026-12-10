import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/source/queries_controller.dart';
import 'package:qora_devtools_overlay/src/ui/panel_scope.dart';
import 'package:qora_devtools_overlay/src/ui/shared/num_ext.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_theme.dart';

class PanelHeader extends StatelessWidget {
  final VoidCallback onClose;
  final VoidCallback onToggleExpand;
  final bool isExpanded;

  const PanelHeader({
    super.key,
    required this.onClose,
    required this.onToggleExpand,
    this.isExpanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final activeCount = context.watchPanel<QueriesController>().fetchingCount;
    final theme = DevtoolsTheme.of(context);

    return Container(
      color: theme.colors.background,
      height: DevtoolsSpacing.panelHeaderHeight,
      padding: 16.edgeInsetsH,
      child: Row(
        children: [
          // Logo Q
          Text(
            'Q',
            style: TextStyle(
              color: theme.colors.accent,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Qora Devtools',
            style: theme.text.sectionTitle,
          ),
          const SizedBox(width: 8),
          // Number of fetches running
          if (activeCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colors.accent.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '$activeCount fetching',
                style:
                    theme.text.smallMuted.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          const Spacer(),
          // Expand
          IconButton(
            icon: Icon(
                isExpanded ? LucideIcons.minimize2 : LucideIcons.maximize2,
                size: 16),
            onPressed: onToggleExpand,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
          // Close
          IconButton(
            icon: const Icon(LucideIcons.x, size: 16),
            onPressed: onClose,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
        ],
      ),
    );
  }
}
