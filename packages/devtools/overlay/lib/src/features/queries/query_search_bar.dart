import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

class QuerySearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  /// Focus of the field, the target of the `/` shortcut.
  final FocusNode? focusNode;

  const QuerySearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    return SizedBox(
      height: math.max(DevtoolsSpacing.searchBarHeight, context.tapTarget),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        style: theme.text.body,
        decoration: InputDecoration(
          filled: true,
          fillColor: theme.colors.inputBackground,
          hintText: 'Search queries...',
          hintStyle: TextStyle(color: theme.colors.textMuted),
          prefixIcon: const Icon(LucideIcons.search),
          border: InputBorder.none,
          focusedBorder: InputBorder.none,
          enabledBorder: InputBorder.none,
          isDense: true,
          contentPadding: DevtoolsSpacing.searchBarPadding.edgeInsetsA,
        ),
      ),
    );
  }
}
