import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_explorer.dart';
import 'package:qora_devtools_overlay/src/source/inspectable.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutation_inspector_notifier.dart';
import 'package:qora_devtools_overlay/src/design/components/inspector_widgets.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/components/status_badge.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_shared/qora_devtools_shared.dart';

/// Inspector detail view for a selected mutation.
///
/// Two tabs (memorised across selections):
/// - OVERVIEW: key, status and timestamps
/// - DETAILS: variables, then the result or the error
class MutationInspector extends StatefulWidget {
  const MutationInspector({super.key});

  @override
  State<MutationInspector> createState() => _MutationInspectorState();
}

class _MutationInspectorState extends State<MutationInspector>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = context.watchPanel<MutationInspectorNotifier>();
    final detail = notifier.detail;
    final theme = DevtoolsTheme.of(context);

    if (detail == null) {
      return Center(
        child: Text(
          'Select a mutation to inspect',
          style: TextStyle(color: theme.colors.textMuted, fontSize: 13),
        ),
      );
    }

    return Column(
      children: [
        // ── Tab bar ─────────────────────────────────────────────────────────
        SizedBox(
          height: math.max(DevtoolsSpacing.tabHeight, context.tapTarget),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            indicatorSize: TabBarIndicatorSize.tab,
            padding: 12.edgeInsetsH,
            labelPadding: 12.edgeInsetsH,
            tabAlignment: TabAlignment.start,
            tabs: const [Tab(text: 'Overview'), Tab(text: 'Details')],
            labelStyle: theme.text.tab,
          ),
        ),

        // ── Tab content ──────────────────────────────────────────────────────
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // ── OVERVIEW ──────────────────────────────────────────────────
              ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  // MUTATION KEY
                  if (detail.key != null && detail.key!.isNotEmpty)
                    InspectorSection(
                      label: 'Mutation key',
                      child: Container(
                        padding: [8, 10].edgeInsetsVH,
                        decoration: BoxDecoration(
                          color: theme.colors.panelSecondary,
                          borderRadius: 4.borderRadiusA,
                        ),
                        child: Text(
                          detail.key!.fmtKey(),
                          style: theme.text.code,
                        ),
                      ),
                    ),
                  // STATUS
                  InspectorSection(
                    label: 'Status',
                    child: StatusBadge(status: detail.status),
                  ),

                  // METADATA
                  InspectorSection(
                    label: 'Metadata',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InspectorMetaRow(
                            'Created At', detail.createdAt.fmtDateTime()),
                        if (detail.updatedAt != null)
                          InspectorMetaRow(
                              'Updated At', detail.updatedAt!.fmtDateTime()),
                        if (detail.elapsedMs != null)
                          InspectorMetaRow(
                              'Duration:', '${detail.elapsedMs}ms'),
                      ],
                    ),
                  ),
                ],
              ),

              // ── DATA ──────────────────────────────────────────────────────
              ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  // VARIABLES
                  InspectorSection(
                    label: 'Variables',
                    child: JsonExplorer(
                      convert: toInspectable,
                      key: ValueKey('${detail.id}_vars'),
                      data: detail.variables,
                    ),
                  ),

                  // DATA: server response on success
                  if (detail.data != null)
                    InspectorSection(
                      label: 'Data',
                      child: JsonExplorer(
                        convert: toInspectable,
                        key: ValueKey('${detail.id}_data'),
                        data: detail.data,
                      ),
                    ),

                  // ERROR: on failure
                  if (detail.error != null)
                    InspectorSection(
                      label: 'Error',
                      child: JsonExplorer(
                        convert: toInspectable,
                        key: ValueKey('${detail.id}_error'),
                        data: detail.error,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
