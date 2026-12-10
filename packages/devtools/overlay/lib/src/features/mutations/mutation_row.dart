import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_shared/qora_devtools_shared.dart';

class MutationRow extends StatelessWidget {
  final MutationEvent mutation;
  final VoidCallback onTap;
  final bool isSelected;

  /// Round-trip duration from `started` to `settled`, or `null` if pending.
  final int? elapsedMs;

  const MutationRow({
    super.key,
    required this.mutation,
    required this.onTap,
    this.isSelected = false,
    this.elapsedMs,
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
            _StatusDot(status: _queryStatus(mutation)),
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
                          mutation.timestampMs.fmtTimeAgo(),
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

  _MutationStatus _queryStatus(MutationEvent e) {
    if (e.type == MutationEventType.settled) {
      return (e.success ?? false)
          ? _MutationStatus.success
          : _MutationStatus.error;
    }
    return _MutationStatus.pending;
  }
}

// ── Status enum ──────────────────────────────────────────────────────────────

enum _MutationStatus {
  pending,
  success,
  error;

  Color color(DevtoolsColorTokens colors) => switch (this) {
        pending => colors.statusFetching,
        success => colors.statusFresh,
        error => colors.statusError,
      };
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});

  final _MutationStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: 6.edgeInsetsT,
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: status.color(DevtoolsTheme.of(context).colors),
        shape: BoxShape.circle,
      ),
    );
  }
}
