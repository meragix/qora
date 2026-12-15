import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// A message in place of an empty list or an unselected detail: centred,
/// on as many lines as it needs, clear of the panel edges.
class EmptyState extends StatelessWidget {
  /// Creates empty state widget.
  const EmptyState({
    super.key,
    required this.message,
  });

  /// Empty-state message.
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: DevtoolsTheme.of(context).text.bodyMuted,
        ),
      ),
    );
  }
}
