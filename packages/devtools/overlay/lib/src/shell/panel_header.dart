import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/features/settings/devtools_settings.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_controller.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_row.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/shell/shell_geometry.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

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
    final theme = DevtoolsTheme.of(context);

    return Container(
      color: theme.colors.background,
      height: context.tapTarget > DevtoolsSpacing.panelHeaderHeight
          ? context.tapTarget
          : DevtoolsSpacing.panelHeaderHeight,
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
          const SizedBox(width: 12),
          // Scrolls on narrow panels instead of pushing the buttons out.
          const Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: _StatusChips(),
            ),
          ),
          if (dock case final dock?)
            _DockMenu(dock: dock, onChanged: onDockChanged),
          const _SettingsMenu(),
          // Expand
          IconButton(
            tooltip: isExpanded ? 'Restore size' : 'Maximize',
            icon: Icon(
                isExpanded ? LucideIcons.minimize2 : LucideIcons.maximize2,
                size: 16),
            onPressed: onToggleExpand,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints(
              minWidth: context.tapTarget,
              minHeight: context.tapTarget,
            ),
          ),
          // Close
          IconButton(
            tooltip: 'Close',
            icon: const Icon(LucideIcons.x, size: 16),
            onPressed: onClose,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints(
              minWidth: context.tapTarget,
              minHeight: context.tapTarget,
            ),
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
            // Focus in the menu: Escape then closes the menu, not the panel.
            autofocus: d == PanelDock.values.first,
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
        constraints: BoxConstraints(
          minWidth: context.tapTarget,
          minHeight: context.tapTarget,
        ),
      ),
    );
  }
}

String _capitalize(String s) => '${s[0].toUpperCase()}${s.substring(1)}';

/// One chip per status with its count; tapping one narrows the Queries list
/// to the selected statuses.
class _StatusChips extends StatelessWidget {
  const _StatusChips();

  @override
  Widget build(BuildContext context) {
    final counts = context.watchPanel<QueriesController>().statusCounts;
    final settings = context.watchPanel<DevtoolsSettings>();
    return Row(
      children: [
        for (final status in QueryStatus.values)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _StatusChip(
              status: status,
              count: counts[status] ?? 0,
              selected: settings.statuses.contains(status),
              onTap: () => settings.toggleStatus(status),
            ),
          ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.status,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final QueryStatus status;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    final color = queryStatusColor(status, theme.colors);
    final label = '${_capitalize(status.name)} $count';
    // Zero counts stay visible, dimmed, so the row does not jump.
    return Opacity(
      opacity: count == 0 && !selected ? 0.45 : 1,
      child: Semantics(
        button: true,
        selected: selected,
        label: 'Filter by $label',
        excludeSemantics: true,
        onTap: onTap,
        // The pill stays small and carries the ink; the target around it
        // is full size.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: context.tapTarget),
            child: Center(
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: selected ? color.withValues(alpha: .15) : null,
                    border: Border.all(
                      color: selected ? color : theme.colors.border,
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration:
                            BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: theme.text.small.copyWith(
                          color: selected
                              ? theme.colors.textPrimary
                              : theme.colors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Theme and list preferences.
class _SettingsMenu extends StatelessWidget {
  const _SettingsMenu();

  @override
  Widget build(BuildContext context) {
    final settings = context.watchPanel<DevtoolsSettings>();
    final theme = DevtoolsTheme.of(context);
    Widget check(bool on) => Icon(
          on ? LucideIcons.check : null,
          size: 14,
          color: theme.colors.accent,
        );
    return MenuAnchor(
      menuChildren: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Text('Theme', style: theme.text.smallMuted),
        ),
        for (final pref in ThemePreference.values)
          MenuItemButton(
            // Focus in the menu: Escape then closes the menu, not the panel.
            autofocus: pref == ThemePreference.values.first,
            leadingIcon: check(settings.theme == pref),
            closeOnActivate: false,
            onPressed: () => settings.theme = pref,
            child: Text(_capitalize(pref.name), style: theme.text.body),
          ),
        const Divider(height: 1),
        MenuItemButton(
          leadingIcon: check(settings.hideInactive),
          closeOnActivate: false,
          onPressed: () => settings.hideInactive = !settings.hideInactive,
          child: Text('Hide inactive queries', style: theme.text.body),
        ),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: 'Settings',
        icon: const Icon(LucideIcons.settings, size: 16),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        padding: EdgeInsets.zero,
        constraints: BoxConstraints(
          minWidth: context.tapTarget,
          minHeight: context.tapTarget,
        ),
      ),
    );
  }
}
