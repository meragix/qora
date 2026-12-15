import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/features/timeline/timeline_notifier.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_overlay/src/model/timeline_event.dart';
import 'package:qora_devtools_overlay/src/design/format.dart';

typedef EventStyle = ({IconData icon, Color color});

/// Timeline tab: column 3, first tab of the Mutations panel.
///
/// Shows all [TimelineEvent]s in reverse-chronological order with a filter
/// input, pause toggle, and clear button. While paused, a pill counts the
/// buffered events and resumes on tap. Reads [TimelineNotifier] from the
/// widget tree.
class TimelineTab extends StatefulWidget {
  const TimelineTab({super.key});

  @override
  State<TimelineTab> createState() => _TimelineTabState();
}

class _TimelineTabState extends State<TimelineTab> {
  final _filterController = TextEditingController();

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = context.watchPanel<TimelineNotifier>();
    final events = notifier.filteredEvents;
    final colors = DevtoolsTheme.of(context).colors;
    final target = context.tapTarget;

    return ColoredBox(
      color: colors.background,
      child: Column(
        children: [
          // ── Toolbar ────────────────────────────────────────────────
          LayoutBuilder(
            builder: (context, constraints) {
              // Two buttons, the gap between them and the gap after the
              // filter are fixed; the filter takes what remains, up to 100
              // px, and hides below 40 px.
              final filterWidth = (constraints.maxWidth - 16 - target * 2 - 8)
                  .clamp(0.0, 100.0);
              final showFilter = filterWidth >= 40;
              return Container(
                padding: [6, 8].edgeInsetsVH,
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'TIMELINE (${events.length} EVENTS)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    if (showFilter) ...[
                      SizedBox(
                        width: filterWidth,
                        height: target,
                        child: TextField(
                          controller: _filterController,
                          onChanged: notifier.setFilter,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 11,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Filter...',
                            hintStyle: TextStyle(
                              color: colors.textMuted,
                              fontSize: 11,
                            ),
                            prefixIcon: Icon(
                              LucideIcons.listFilter,
                              size: 12,
                              color: colors.textDisabled,
                            ),
                            prefixIconConstraints: const BoxConstraints(
                                minWidth: 28, minHeight: 0),
                            suffixIcon: notifier.filter.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear filter',
                                    onPressed: () {
                                      _filterController.clear();
                                      notifier.setFilter('');
                                    },
                                    padding: EdgeInsets.zero,
                                    constraints: BoxConstraints.tightFor(
                                      width: target,
                                      height: target,
                                    ),
                                    icon: Icon(
                                      LucideIcons.x,
                                      size: 12,
                                      color: colors.textDisabled,
                                    ),
                                  )
                                : null,
                            suffixIconConstraints:
                                BoxConstraints(minWidth: target, minHeight: 0),
                            filled: true,
                            fillColor: colors.inputBackground,
                            border: OutlineInputBorder(
                              borderRadius: 4.borderRadiusA,
                              borderSide: BorderSide(color: colors.inputBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: 4.borderRadiusA,
                              borderSide: BorderSide(color: colors.inputBorder),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: 4.borderRadiusA,
                              borderSide: BorderSide(color: colors.accent),
                            ),
                            contentPadding: 8.edgeInsetsH,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    // Shows the action, not the state: play while paused.
                    _IconButton(
                      icon: notifier.paused
                          ? LucideIcons.play
                          : LucideIcons.pause,
                      tooltip: notifier.paused
                          ? 'Resume timeline'
                          : 'Pause timeline',
                      isActive: notifier.paused,
                      color: colors.warning,
                      onTap: notifier.togglePause,
                    ),
                    const SizedBox(width: 4),
                    _IconButton(
                      icon: LucideIcons.trash2,
                      tooltip: 'Clear all',
                      onTap: notifier.clear,
                      color: colors.danger,
                    ),
                  ],
                ),
              );
            },
          ),
          // ── List ───────────────────────────────────────────────────
          Expanded(
            child: Stack(
              children: [
                ListView.builder(
                  itemCount: events.length,
                  itemBuilder: (context, i) => Column(
                    children: [
                      TimelineEventRow(event: events[i]),
                      Divider(
                          height: DevtoolsSpacing.borderWidth,
                          color: colors.surfaceRaised),
                    ],
                  ),
                ),
                if (notifier.paused && notifier.pendingCount > 0)
                  Positioned(
                    top: 8,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: _NewEventsPill(
                        count: notifier.pendingCount,
                        onTap: notifier.togglePause,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Counts the events buffered by the pause; tapping it resumes.
class _NewEventsPill extends StatelessWidget {
  const _NewEventsPill({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    final label = count == 1 ? '1 new event' : '$count new events';
    return Semantics(
      button: true,
      label: '$label, resume timeline',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: theme.colors.accent,
        shape: const StadiumBorder(),
        elevation: 2,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Container(
            constraints: BoxConstraints(minHeight: context.tapTarget),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.arrowUp,
                    size: 12, color: theme.colors.onAccent),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: theme.text.small.copyWith(
                    color: theme.colors.onAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Event row ────────────────────────────────────────────────────────────────

/// Row width under which [TimelineEventRow] hides the time.
const double _kMinWidthWithTime = 160;

/// Single row in the timeline list: coloured icon + event type + key + timestamp.
class TimelineEventRow extends StatelessWidget {
  final TimelineEvent event;

  const TimelineEventRow({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    final colors = DevtoolsTheme.of(context).colors;
    final style = _getEventStyle(event.type, colors);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {},
        mouseCursor: SystemMouseCursors.text,
        hoverColor: colors.panel.withValues(alpha: 0.5),
        child: Padding(
          padding: [8, 10].edgeInsetsVH,
          // The icon and the time alone take about 116 px; under this
          // width the time goes so the type and key keep some room.
          child: LayoutBuilder(
            builder: (context, constraints) => Row(children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: style.color.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(style.icon, size: 12, color: style.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        // setQueryData reports through the optimistic hook,
                        // but it is not always optimistic: name what happened.
                        text: event.type == TimelineEventType.optimisticUpdate
                            ? 'Set Query Data'
                            : event.type.displayName,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12,
                          fontFamily: 'monospace',
                        ),
                        children: [
                          if (event.duration != null)
                            TextSpan(
                              text: ' (${event.duration}ms)',
                              style: TextStyle(
                                color: colors.textDisabled,
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      event.key != null && event.key != ''
                          ? event.key!.fmtQueryKey()
                          : event.mutationId ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: colors.textDisabled,
                      ),
                    ),
                  ],
                ),
              ),
              if (constraints.maxWidth >= _kMinWidthWithTime)
                Text(
                  _fmtTime(event.timestamp),
                  style: TextStyle(
                    color: colors.textDisabled,
                    fontSize: 11,
                    fontFamily: 'monospace',
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  EventStyle _getEventStyle(
    TimelineEventType type,
    DevtoolsColorTokens colors,
  ) {
    return switch (type) {
      TimelineEventType.queryCreated => (
          icon: LucideIcons.plus,
          color: colors.info
        ),
      TimelineEventType.fetchStarted => (
          icon: LucideIcons.play,
          color: colors.statusFetching
        ),
      TimelineEventType.fetchSuccess => (
          icon: LucideIcons.circleCheckBig,
          color: colors.statusFresh
        ),
      TimelineEventType.fetchError => (
          icon: LucideIcons.circleX,
          color: colors.statusError
        ),
      TimelineEventType.queryInvalidated => (
          icon: LucideIcons.refreshCcw,
          color: colors.statusStale
        ),
      TimelineEventType.queryCancelled => (
          icon: LucideIcons.ban,
          color: colors.textMuted
        ),
      TimelineEventType.cacheCleared => (
          icon: LucideIcons.trash2,
          color: colors.textMuted
        ),
      TimelineEventType.queryRemoved => (
          icon: LucideIcons.trash2,
          color: colors.danger
        ),
      TimelineEventType.queryMarkedStale => (
          icon: LucideIcons.clock,
          color: colors.statusStale
        ),
      TimelineEventType.mutationStarted => (
          icon: LucideIcons.send,
          color: colors.accent
        ),
      TimelineEventType.mutationSuccess => (
          icon: LucideIcons.circleCheckBig,
          color: colors.success
        ),
      TimelineEventType.mutationError => (
          icon: LucideIcons.circleX,
          color: colors.danger
        ),
      TimelineEventType.optimisticUpdate => (
          icon: LucideIcons.zap,
          color: colors.warning
        ),
    };
  }

  String _fmtTime(DateTime dt) => '${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}:'
      '${dt.second.toString().padLeft(2, '0')}.'
      '${dt.millisecond.toString().padLeft(3, '0')}';
}

class _IconButton extends StatefulWidget {
  const _IconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
    this.isActive = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;
  final bool isActive;

  @override
  State<_IconButton> createState() => _IconButtonState();
}

class _IconButtonState extends State<_IconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = DevtoolsTheme.of(context).colors;
    final accent = widget.color ?? colors.textDisabled;
    final bg = widget.isActive
        ? accent.withValues(alpha: 0.15)
        : _hovered
            ? colors.surfaceRaised
            : colors.panel;

    final target = context.tapTarget;
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: widget.tooltip,
        excludeSemantics: true,
        onTap: widget.onTap,
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: target,
              height: target,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(6),
                border: widget.isActive
                    ? Border.all(color: accent.withValues(alpha: 0.3), width: 1)
                    : null,
              ),
              child: Icon(
                widget.icon,
                size: 13,
                color: widget.isActive
                    ? accent
                    : _hovered
                        ? colors.textSecondary
                        : colors.textDisabled,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
