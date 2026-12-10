import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/source/queries_controller.dart';
import 'package:qora_devtools_overlay/src/ui/panel_scope.dart';
import 'package:qora_devtools_overlay/src/ui/shared/num_ext.dart';
import 'package:qora_devtools_overlay/src/ui/shell/shell_geometry.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_theme.dart';

class PanelHeader extends StatelessWidget {
  final VoidCallback onClose;
  final VoidCallback onToggleExpand;
  final bool isExpanded;

  /// Current dock edge, or null on a phone, where the panel is a sheet and
  /// the dock menu is hidden.
  final PanelDock? dock;

  /// Called with the edge picked in the dock menu.
  final ValueChanged<PanelDock>? onDockChanged;

  const PanelHeader({
    super.key,
    required this.onClose,
    required this.onToggleExpand,
    this.isExpanded = false,
    this.dock,
    this.onDockChanged,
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
            'Qora',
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
                'Fetching $activeCount',
                style:
                    theme.text.smallMuted.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          const Spacer(),
          if (dock case final dock?)
            _DockMenu(dock: dock, onChanged: onDockChanged),
          // Expand
          IconButton(
            tooltip: isExpanded ? 'Restore size' : 'Maximize',
            icon: Icon(
                isExpanded ? LucideIcons.minimize2 : LucideIcons.maximize2,
                size: 16),
            onPressed: onToggleExpand,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
          // Close
          IconButton(
            tooltip: 'Close',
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

IconData _dockIcon(PanelDock dock) => switch (dock) {
      PanelDock.bottom => LucideIcons.panelBottom,
      PanelDock.top => LucideIcons.panelTop,
      PanelDock.left => LucideIcons.panelLeft,
      PanelDock.right => LucideIcons.panelRight,
    };

/// Picks the screen edge of the docked panel.
class _DockMenu extends StatelessWidget {
  const _DockMenu({required this.dock, required this.onChanged});

  final PanelDock dock;
  final ValueChanged<PanelDock>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    return MenuAnchor(
      menuChildren: [
        for (final d in PanelDock.values)
          MenuItemButton(
            leadingIcon: Icon(_dockIcon(d), size: 14),
            onPressed: () => onChanged?.call(d),
            child: Text(
              '${d.name[0].toUpperCase()}${d.name.substring(1)}',
              style: d == dock
                  ? theme.text.body.copyWith(color: theme.colors.accent)
                  : theme.text.body,
            ),
          ),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: 'Dock position',
        icon: Icon(_dockIcon(dock), size: 16),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
      ),
    );
  }
}
