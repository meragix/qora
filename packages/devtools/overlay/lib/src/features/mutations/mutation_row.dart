import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_overlay/src/model/mutation_view.dart';
import 'package:qora_devtools_overlay/src/design/format.dart';

class MutationRow extends StatelessWidget {
  final MutationView mutation;
  final VoidCallback onTap;
  final bool isSelected;

  const MutationRow({
    super.key,
    required this.mutation,
    required this.onTap,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    final elapsedMs = mutation.elapsed?.inMilliseconds;
    return InkWell(
      onTap: onTap,
      hoverColor: theme.colors.rowHover,
      child: Container(
        decoration: BoxDecoration(
          color: isSelected ? theme.colors.rowSelected : Colors.transparent,
          border: Border(
            left: isSelected
                ? BorderSide(
                    color: theme.colors.accent,
                    width: 2,
                  )
                : BorderSide.none,
          ),
        ),
        padding: [8, 10].edgeInsetsVH,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusDot(outcome: mutation.outcome),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mutation.key != ''
                        ? mutation.key.fmtQueryKey()
                        : mutation.id,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.text.queryKey,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Icon(Icons.access_time_rounded,
                            size: 13, color: theme.colors.textDisabled),
                        const SizedBox(width: 3),
                        Text(
                          (mutation.settledAt ?? mutation.startedAt)
                              .fmtTimeAgo(),
                          style: TextStyle(
                              fontSize: 10, color: theme.colors.textDisabled),
                        ),
                        if (elapsedMs != null) ...[
                          const SizedBox(width: 12),
                          Text(
                            '${elapsedMs}ms',
                            style: TextStyle(
                                fontSize: 10, color: theme.colors.textDisabled),
                          ),
                        ],
                      ],
                    ),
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

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.outcome});

  final MutationOutcome outcome;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: 6.edgeInsetsT,
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: _color(outcome, DevtoolsTheme.of(context).colors),
        shape: BoxShape.circle,
      ),
    );
  }
}

Color _color(MutationOutcome outcome, DevtoolsColorTokens colors) =>
    switch (outcome) {
      MutationOutcome.pending => colors.statusFetching,
      MutationOutcome.success => colors.statusFresh,
      MutationOutcome.error => colors.statusError,
    };
