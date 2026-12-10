import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/model/queue_entry_view.dart';
import 'package:qora_devtools_overlay/src/features/queue/queue_controller.dart';
import 'package:qora_devtools_overlay/src/features/queue/queue_row.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/components/empty_state.dart';
import 'package:qora_devtools_overlay/src/design/components/panel_section.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';

/// The calls waiting in the client's mutation queue, in the order they were
/// made. Read only: retrying or discarding stays the app's decision.
class QueueTab extends StatelessWidget {
  const QueueTab({super.key, required this.onEntryTap});

  final void Function(QueueEntryView) onEntryTap;

  @override
  Widget build(BuildContext context) {
    final notifier = context.watchPanel<QueueController>();

    final entries = notifier.entries;
    if (entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: EmptyState(
          message: 'The mutation queue is empty. Calls to a registered '
              'mutation with offlineQueue: true wait here until they are '
              'sent.',
        ),
      );
    }

    return Column(
      children: [
        PanelSection(label: 'QUEUE (${entries.length})'),
        Expanded(
          child: ListView.separated(
            itemCount: entries.length,
            separatorBuilder: (_, __) =>
                Divider(height: DevtoolsSpacing.borderWidth),
            itemBuilder: (_, i) => QueueRow(
              entry: entries[i],
              isSelected: notifier.selectedId == entries[i].mutationId,
              onTap: () => onEntryTap(entries[i]),
            ),
          ),
        ),
      ],
    );
  }
}
