import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_theme.dart';

/// Coloured pill badge displaying a mutation or query status string.
///
/// Supported status values and their colours:
///
/// | Status      | Color                              |
/// |-------------|------------------------------------|
/// | `success`   | [DevtoolsColorTokens.success]      |
/// | `error`     | [DevtoolsColorTokens.danger]       |
/// | `pending`   | [DevtoolsColorTokens.statusFetching] |
/// | _(other)_   | [DevtoolsColorTokens.statusInactive] |
///
/// The background is the same color, translucent, so the pill reads on both
/// themes.
class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final colors = DevtoolsTheme.of(context).colors;
    final fg = switch (status) {
      'success' => colors.success,
      'error' => colors.danger,
      'pending' => colors.statusFetching,
      _ => colors.statusInactive,
    };
    final bg = fg.withValues(alpha: .15);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
