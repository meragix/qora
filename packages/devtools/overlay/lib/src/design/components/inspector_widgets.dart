import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

// Internal shared widgets for the query and mutation inspector panels.
// Not exported from the library barrel.

/// Labeled section block used in inspector detail panels.
///
/// Renders an uppercase section label above a [child] widget with consistent
/// spacing so all sections align visually across the inspector.
class InspectorSection extends StatelessWidget {
  final String label;
  final Widget child;
  final bool showDivider;

  const InspectorSection({
    super.key,
    required this.label,
    required this.child,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.text.smallMuted.copyWith(
              fontWeight: FontWeight.w500,
              letterSpacing: 0.5,
              color: theme.colors.textDisabled,
            ),
          ),
          const SizedBox(height: 8),
          child,
          const SizedBox(height: 10),
          if (showDivider) Divider(height: DevtoolsSpacing.borderWidth),
        ],
      ),
    );
  }
}

/// Key-value metadata row with a fixed-width label column.
class InspectorMetaRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const InspectorMetaRow(this.label, this.value, {super.key, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    return Padding(
      padding: 6.edgeInsetsB,
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: theme.text.smallMuted),
          ),
          Expanded(
            child: Text(
              value,
              style: valueColor != null
                  ? theme.text.code.copyWith(color: valueColor)
                  : theme.text.code,
            ),
          ),
        ],
      ),
    );
  }
}

/// A small action button rendered inside inspector ACTIONS sections.
///
/// [accentColor] tints the background and icon; use it to colour-code
/// actions by severity (blue = safe, orange = warning, red = destructive).
class InspectorActionButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? accentColor;

  const InspectorActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.accentColor,
  });

  @override
  State<InspectorActionButton> createState() => _InspectorActionButtonState();
}

class _InspectorActionButtonState extends State<InspectorActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    // The fill can be light or dark in either theme (a neutral grey in light
    // mode, a saturated accent in dark mode), so the label contrasts with the
    // fill rather than with the panel.
    final fill = widget.accentColor;
    final foreground = fill == null
        ? theme.colors.textPrimary
        : ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
            ? DevtoolsColorTokens.dark.textPrimary
            : DevtoolsColorTokens.light.textPrimary;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: _hovered
              ? widget.accentColor?.withValues(alpha: 0.8)
              : widget.accentColor,
          borderRadius: BorderRadius.circular(6),
        ),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: 6.borderRadiusA,
          child: Container(
            // A mouse needs no more than the label's own height.
            constraints: context.isTouch
                ? BoxConstraints(minHeight: context.tapTarget)
                : null,
            padding: [4, 8].edgeInsetsVH,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 12, color: foreground),
                const SizedBox(width: 4),
                Text(
                  widget.label,
                  style: theme.text.smallMuted.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w500,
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
