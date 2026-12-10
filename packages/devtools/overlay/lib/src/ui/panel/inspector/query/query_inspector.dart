import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/source/queries_controller.dart';
import 'package:qora_devtools_overlay/src/ui/panel/inspector/inspector_widgets.dart';
import 'package:qora_devtools_overlay/src/ui/panel/list/queries/query_row.dart';
import 'package:qora_devtools_overlay/src/ui/shared/empty_state.dart';
import 'package:qora_devtools_overlay/src/ui/shared/json_viewer.dart';
import 'package:qora_devtools_overlay/src/ui/shared/num_ext.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_colors.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_typography.dart';
import 'package:qora_devtools_shared/qora_devtools_shared.dart';

/// Inspector detail view for the selected query.
///
/// Two tabs (memorised across selections):
/// - OVERVIEW: key, actions, metadata;
/// - DATA: the cached data, converted only while this tab is shown.
class QueryInspector extends StatefulWidget {
  const QueryInspector({super.key});

  @override
  State<QueryInspector> createState() => _QueryInspectorState();
}

class _QueryInspectorState extends State<QueryInspector>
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
    if (context.watch<QoraClient?>() == null) {
      return const EmptyState(message: 'Select a query to inspect');
    }
    final controller = context.watch<QueriesController>();
    final query = controller.selected;

    if (query == null) {
      return const EmptyState(message: 'Select a query to inspect');
    }

    return Column(
      children: [
        SizedBox(
          height: DevtoolsSpacing.tabHeight,
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            indicatorSize: TabBarIndicatorSize.tab,
            padding: 12.edgeInsetsH,
            labelPadding: 12.edgeInsetsH,
            tabAlignment: TabAlignment.start,
            tabs: const [Tab(text: 'OVERVIEW'), Tab(text: 'DATA')],
            labelStyle: DevtoolsTypography.tab,
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _Overview(query: query, controller: controller),
              Padding(
                padding: 12.edgeInsetsA,
                child: Container(
                  width: double.infinity,
                  padding: 12.edgeInsetsA,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .3),
                    borderRadius: 8.borderRadiusA,
                  ),
                  child: JsonViewer(
                    key: ValueKey(query.id),
                    data: query.snapshot.state.dataOrNull,
                    toJson: query.snapshot.options?.toJson,
                    virtualized: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.query, required this.controller});

  final QueryView query;
  final QueriesController controller;

  @override
  Widget build(BuildContext context) {
    final s = query.snapshot;
    final dataUpdatedAt = query.dataUpdatedAt;
    final staleAt = query.staleAt;
    final error = s.state.errorOrNull;
    final editable = controller.canEditSelected;

    return ListView(
      padding: 12.edgeInsetsA,
      children: [
        InspectorSection(
          label: 'QUERY KEY',
          child: Container(
            padding: [8, 10].edgeInsetsVH,
            decoration: BoxDecoration(
              color: DevtoolsColors.panelSecondaryBackground,
              borderRadius: 4.borderRadiusA,
            ),
            child: Text(query.id.key.fmtKey(), style: DevtoolsTypography.code),
          ),
        ),
        InspectorSection(
          label: 'ACTIONS',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              InspectorActionButton(
                label: 'Invalidate',
                icon: LucideIcons.circleAlert,
                accentColor: DevtoolsColors.zinc700,
                onTap: controller.invalidate,
              ),
              if (editable) ...[
                InspectorActionButton(
                  label: 'Remove',
                  icon: LucideIcons.trash2,
                  accentColor: const Color(0xFFB91C1C),
                  onTap: controller.remove,
                ),
                InspectorActionButton(
                  label: 'Mark Stale',
                  icon: LucideIcons.clockArrowDown,
                  accentColor: const Color(0xFFB45309),
                  onTap: controller.markStale,
                ),
                InspectorActionButton(
                  label: 'Simulate Error',
                  icon: LucideIcons.circleX,
                  accentColor: const Color(0xFFC2410C),
                  onTap: controller.simulateError,
                ),
              ],
            ],
          ),
        ),
        InspectorSection(
          label: 'STATUS',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InspectorMetaRow(
                'Status:',
                query.status.name,
                valueColor: queryStatusColor(query.status),
              ),
              InspectorMetaRow(
                  'State:', '${s.state.runtimeType}'.split('<').first),
              InspectorMetaRow('Fetch Status:', s.fetchStatus.name),
              InspectorMetaRow('Observers:', '${s.observerCount}'),
              if (!s.isInfinite)
                InspectorMetaRow(
                  'Is Stale:',
                  '${s.isStale}',
                  valueColor: s.isStale
                      ? DevtoolsColors.statusStale
                      : DevtoolsColors.textDisabled,
                ),
              if (s.isInfinite) const InspectorMetaRow('Kind:', 'infinite'),
              if (error != null)
                InspectorMetaRow(
                  'Error:',
                  '$error',
                  valueColor: DevtoolsColors.statusError,
                ),
            ],
          ),
        ),
        InspectorSection(
          label: 'METADATA',
          showDivider: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InspectorMetaRow('Created At:', s.createdAt.fmtDateTime()),
              if (dataUpdatedAt != null)
                InspectorMetaRow(
                    'Data Updated At:', dataUpdatedAt.fmtDateTime()),
              if (staleAt != null)
                InspectorMetaRow('Stale At:', staleAt.fmtDateTime()),
              InspectorMetaRow('GC Time:', _duration(s.gcTime)),
              if (s.gcAt != null)
                InspectorMetaRow('GC At:', s.gcAt!.fmtDateTime()),
              if (s.options != null) ...[
                InspectorMetaRow(
                    'Stale Time:', _duration(s.options!.staleTime)),
                InspectorMetaRow('Retry Count:', '${s.options!.retryCount}'),
                InspectorMetaRow('Network Mode:', s.options!.networkMode.name),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static String _duration(Duration d) {
    if (d.inMilliseconds < 1000) return '${d.inMilliseconds}ms';
    if (d.inSeconds < 120) return '${d.inSeconds}s';
    if (d.inMinutes < 120) return '${d.inMinutes}min';
    return '${d.inHours}h';
  }
}
