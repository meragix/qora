import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/source/panel_clock.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_shared/qora_devtools_shared.dart';

/// Colour of each [QueryStatus] dot.
Color queryStatusColor(QueryStatus status, DevtoolsColorTokens colors) =>
    switch (status) {
      QueryStatus.fetching => colors.statusFetching,
      QueryStatus.paused => colors.statusPaused,
      QueryStatus.error => colors.statusError,
      QueryStatus.inactive => colors.statusInactive,
      QueryStatus.stale => colors.statusStale,
      QueryStatus.fresh => colors.statusFresh,
    };

class QueryRow extends StatelessWidget {
  final QueryView query;
  final VoidCallback onTap;
  final bool isSelected;

  const QueryRow({
    super.key,
    required this.query,
    required this.onTap,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    return InkWell(
      onTap: onTap,
      hoverColor: theme.colors.rowHover,
      child: Container(
        decoration: BoxDecoration(
          color: isSelected ? theme.colors.rowSelected : Colors.transparent,
          border: Border(
            left: isSelected
                ? BorderSide(color: theme.colors.accent, width: 2)
                : BorderSide.none,
          ),
        ),
        padding: [8, 10].edgeInsetsVH,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Tooltip(
              message: query.status.name,
              child: Container(
                margin: 6.edgeInsetsT,
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: queryStatusColor(query.status, theme.colors),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    query.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.text.queryKey,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    children: [
                      _MetaChip(
                        value: '${query.snapshot.observerCount}',
                        icon: LucideIcons.userRound,
                      ),
                      if (query.snapshot.isInfinite)
                        const _MetaChip(
                          value: 'infinite',
                          icon: LucideIcons.listOrdered,
                        ),
                      if (query.staleAt != null) _StaleIn(query.staleAt!),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "stale: 4s", counting down on the shared [PanelClock].
class _StaleIn extends StatelessWidget {
  const _StaleIn(this.staleAt);

  final DateTime staleAt;

  @override
  Widget build(BuildContext context) {
    final now = context.watchPanel<PanelClock>().value;
    final left = staleAt.difference(now).inMilliseconds;
    return _MetaChip(
      label: 'stale: ',
      value: left > 0 ? left.fmtQueryTime() : 'now',
      icon: LucideIcons.clock,
      color: left <= 0 ? DevtoolsTheme.of(context).colors.warning : null,
    );
  }
}

class _MetaChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  const _MetaChip({
    required this.value,
    required this.icon,
    this.label = '',
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: theme.colors.textDisabled),
        const SizedBox(width: 3),
        Text.rich(
          TextSpan(
            style: theme.text.queryMeta,
            children: [
              TextSpan(text: label),
              TextSpan(
                text: value,
                style: theme.text.queryMeta.copyWith(
                  color: color ?? theme.colors.textDisabled,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
