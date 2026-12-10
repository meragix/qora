import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_explorer.dart';
import 'package:qora_devtools_overlay/src/source/inspectable.dart';
import 'package:qora_devtools_overlay/src/features/queue/mutation_queue_notifier.dart';
import 'package:qora_devtools_overlay/src/design/components/inspector_widgets.dart';
import 'package:qora_devtools_overlay/src/features/queue/queue_status_color.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/components/empty_state.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_shared/qora_devtools_shared.dart';

/// Details of the selected call of the mutation queue.
class QueueInspector extends StatelessWidget {
  const QueueInspector({super.key});

  @override
  Widget build(BuildContext context) {
    final notifier = context.watchPanel<MutationQueueNotifier>();
    final entry = notifier.selected;

    if (entry == null) {
      return EmptyState(
        message: notifier.selectedId == null
            ? 'Select a queued call to inspect'
            : 'This call left the queue: it was sent, the app discarded '
                'it, or the app retried it with new variables, which gives '
                'it a new mutation id.',
      );
    }

    final error = entry.lastError;
    final theme = DevtoolsTheme.of(context);
    return ListView(
      padding: 12.edgeInsetsA,
      children: [
        InspectorSection(
          label: 'Mutation key',
          child: Text(entry.key, style: theme.text.code),
        ),
        InspectorSection(
          label: 'Status',
          child: Text(
            entry.status.name,
            style: theme.text.code.copyWith(
              color: queueStatusColor(entry.status, theme.colors),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        InspectorSection(
          label: 'Metadata',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InspectorMetaRow('Mutation ID:', entry.mutationId),
              InspectorMetaRow('Scope:', entry.scope ?? 'none (global lane)'),
              InspectorMetaRow('Enqueued at:', entry.enqueuedAt.fmtDateTime()),
              InspectorMetaRow('Attempts:', '${entry.attempts}'),
            ],
          ),
        ),
        if (error != null)
          InspectorSection(
            label: 'Last error',
            child: SelectableText(
              '$error',
              style: theme.text.code.copyWith(color: theme.colors.danger),
            ),
          ),
        InspectorSection(
          label: 'Variables',
          showDivider: false,
          child: JsonExplorer(
            convert: toInspectable,
            key: ValueKey('${entry.mutationId}_vars'),
            data: _displayable(entry.variables),
          ),
        ),
      ],
    );
  }
}

/// Variables are the objects passed to `mutate`. A JSON round trip calls
/// `toJson()` at every level (nested models, lists of models), so the JSON
/// explorer can expand them; without a `toJson()` they show as `toString()`.
Object? _displayable(Object? variables) {
  try {
    return jsonDecode(jsonEncode(variables));
  } catch (_) {
    return variables;
  }
}
