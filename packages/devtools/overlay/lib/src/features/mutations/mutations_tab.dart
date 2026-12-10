import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutation_inspector_notifier.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutations_notifier.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutation_row.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/components/empty_state.dart';
import 'package:qora_devtools_overlay/src/design/components/panel_section.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_shared/qora_devtools_shared.dart';

class MutationsTab extends StatefulWidget {
  final void Function(MutationEvent) onMutationTap;

  const MutationsTab({super.key, required this.onMutationTap});

  @override
  State<MutationsTab> createState() => _MutationsTabState();
}

class _MutationsTabState extends State<MutationsTab> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = context.watchPanel<MutationsNotifier>();
    final mutations = notifier.mutations.reversed.toList();
    // Drive active highlight from the notifier so it survives tab switches.
    final selectedId =
        context.watchPanel<MutationInspectorNotifier>().selected?.id;

    if (mutations.isEmpty) {
      return const EmptyState(
        message: 'No mutations yet. They appear here when a mutation runs.',
      );
    }

    return Column(
      children: [
        PanelSection(label: 'MUTATIONS (${mutations.length})'),
        Expanded(
          child: ListView.builder(
            itemCount: mutations.length,
            itemBuilder: (_, i) => Column(
              children: [
                Divider(height: DevtoolsSpacing.borderWidth),
                MutationRow(
                  mutation: mutations[i],
                  isSelected: selectedId == mutations[i].id,
                  elapsedMs: notifier.startedAtMs(mutations[i].id) != null &&
                          mutations[i].type == MutationEventType.settled
                      ? mutations[i].timestampMs -
                          notifier.startedAtMs(mutations[i].id)!
                      : null,
                  onTap: () => widget.onMutationTap(mutations[i]),
                ),
                if (i == mutations.length - 1)
                  Divider(height: DevtoolsSpacing.borderWidth),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
