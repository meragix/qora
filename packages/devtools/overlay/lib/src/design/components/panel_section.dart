import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

class PanelSection extends StatelessWidget {
  final String label;

  const PanelSection({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    return Container(
      height: 36,
      padding: 12.edgeInsetsH,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.colors.border)),
      ),
      alignment: Alignment.centerLeft,
      child: Text(
        label,
        style: theme.text.tab,
      ),
    );
  }
}
