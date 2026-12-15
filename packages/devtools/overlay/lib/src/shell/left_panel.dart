import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/model/queue_entry_view.dart';
import 'package:qora_devtools_overlay/src/features/queue/queue_controller.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutations_controller.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_controller.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_tab.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutations_tab.dart';
import 'package:qora_devtools_overlay/src/features/queue/queue_tab.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_overlay/src/model/mutation_view.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_search_focus.dart';

class LeftPanel extends StatefulWidget {
  final void Function(QueryView) onQueryTap;
  final void Function(MutationView) onMutationTap;
  final void Function(QueueEntryView) onQueueEntryTap;

  /// Called with `0` (queries), `1` (mutations) or `2` (queue) when the tab
  /// changes.
  final void Function(int index) onTabChanged;

  const LeftPanel({
    super.key,
    required this.onQueryTap,
    required this.onMutationTap,
    required this.onQueueEntryTap,
    required this.onTabChanged,
  });

  @override
  State<LeftPanel> createState() => _LeftPanelState();
}

class _LeftPanelState extends State<LeftPanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        widget.onTabChanged(_tabController.index);
      }
    });
  }

  QuerySearchFocus? _search;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final search = context.readPanel<QuerySearchFocus>();
    if (search != _search) {
      _search?.removeListener(_onSearch);
      _search = search..addListener(_onSearch);
    }
  }

  void _onSearch() => _tabController.index = 0;

  @override
  void dispose() {
    _search?.removeListener(_onSearch);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: math.max(DevtoolsSpacing.tabHeight, context.tapTarget),
          child: TabBar(
            controller: _tabController,
            indicatorSize: TabBarIndicatorSize.tab,
            tabs: const [
              Tab(child: _QueriesTabLabel()),
              Tab(child: _MutationsTabLabel()),
              Tab(child: _QueueTabLabel()),
            ],
            labelStyle: DevtoolsTheme.of(context).text.tab,
            // Scrollable so a narrow column or a large text scale never
            // wraps or clips a label; same layout as the inspector tabs.
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelPadding: 10.edgeInsetsH,
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              QueriesTab(onQueryTap: widget.onQueryTap),
              MutationsTab(onMutationTap: widget.onMutationTap),
              QueueTab(onEntryTap: widget.onQueueEntryTap),
            ],
          ),
        ),
      ],
    );
  }
}

// Each label watches only its own source, so a cache event rebuilds one
// label and not the whole tab bar.

class _QueriesTabLabel extends StatelessWidget {
  const _QueriesTabLabel();

  @override
  Widget build(BuildContext context) => _TabLabel(
      'Queries (${context.watchPanel<QueriesController>().queries.length})');
}

class _MutationsTabLabel extends StatelessWidget {
  const _MutationsTabLabel();

  @override
  Widget build(BuildContext context) => _TabLabel(
      'Mutations (${context.watchPanel<MutationsController>().mutations.length})');
}

class _QueueTabLabel extends StatelessWidget {
  const _QueueTabLabel();

  @override
  Widget build(BuildContext context) => _TabLabel(
      'Queue (${context.watchPanel<QueueController>().entries.length})');
}

/// A tab label on one line: the bar scrolls when the docked list column is
/// too narrow, so a larger text scale is kept rather than shrunk.
class _TabLabel extends StatelessWidget {
  const _TabLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, maxLines: 1, softWrap: false);
}
