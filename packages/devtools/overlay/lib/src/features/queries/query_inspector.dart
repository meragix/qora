import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/explorer_controller.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_explorer.dart';
import 'package:qora_devtools_overlay/src/features/timeline/timeline_notifier.dart';
import 'package:qora_devtools_overlay/src/model/data_edit.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/source/inspectable.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_controller.dart';
import 'package:qora_devtools_overlay/src/design/components/inspector_widgets.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_row.dart';
import 'package:qora_devtools_overlay/src/features/timeline/timeline_tab.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/components/empty_state.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_shared/qora_devtools_shared.dart';
import 'package:qora_devtools_overlay/src/design/responsive.dart';

/// Details of the selected query: a summary with the actions, then the
/// Data, Options and History tabs (the tab is kept across selections).
class QueryInspector extends StatefulWidget {
  const QueryInspector({super.key});

  @override
  State<QueryInspector> createState() => _QueryInspectorState();
}

class _QueryInspectorState extends State<QueryInspector>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // One explorer state per query, above the tab view that disposes the
  // Data tab: open branches, search and drafts survive switching tabs and
  // queries.
  final _explorers = <QueryId, JsonExplorerController>{};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    for (final explorer in _explorers.values) {
      explorer.dispose();
    }
    super.dispose();
  }

  JsonExplorerController _explorerFor(
      QueriesController controller, QueryId id) {
    if (!_explorers.containsKey(id)) {
      final live = {for (final q in controller.queries) q.id};
      _explorers.removeWhere((key, explorer) {
        final gone = !live.contains(key);
        if (gone) explorer.dispose();
        return gone;
      });
    }
    return _explorers.putIfAbsent(id, JsonExplorerController.new);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watchPanel<QueriesController>();
    final query = controller.selected;

    if (query == null) {
      return EmptyState(
        message: controller.selectedId == null
            ? 'Select a query to inspect'
            : 'This query was removed from the cache.',
      );
    }
    final theme = DevtoolsTheme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          // The summary scrolls on its own past 45 % of the height, so the
          // tabs keep room on a short sheet.
          ConstrainedBox(
            constraints:
                BoxConstraints(maxHeight: constraints.maxHeight * 0.45),
            child: SingleChildScrollView(
              padding: 12.edgeInsetsA,
              child: _Summary(query: query, controller: controller),
            ),
          ),
          const Divider(height: 1),
          SizedBox(
            height: math.max(DevtoolsSpacing.tabHeight, context.tapTarget),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              indicatorSize: TabBarIndicatorSize.tab,
              padding: 12.edgeInsetsH,
              labelPadding: 12.edgeInsetsH,
              tabAlignment: TabAlignment.start,
              tabs: const [
                Tab(text: 'Data'),
                Tab(text: 'Options'),
                Tab(text: 'History'),
              ],
              labelStyle: theme.text.tab,
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _DataTab(
                  query: query,
                  controller: controller,
                  explorer: _explorerFor(controller, query.id),
                ),
                _OptionsTab(query: query, defaults: controller.client),
                _HistoryTab(query: query),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The summary's action buttons: one row that scrolls sideways on a touch
/// phone, where full-size targets in several rows would leave the data tab
/// almost no room in the sheet; a wrap everywhere else, so every action
/// stays in view.
class _Actions extends StatelessWidget {
  const _Actions({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < kMobileBreakpoint;
    if (!context.isTouch || !phone) {
      return Wrap(spacing: 6, runSpacing: 6, children: children);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            child,
          ],
        ],
      ),
    );
  }
}

/// Key, one-line status, error, and the actions.
class _Summary extends StatelessWidget {
  const _Summary({required this.query, required this.controller});

  final QueryView query;
  final QueriesController controller;

  @override
  Widget build(BuildContext context) {
    final s = query.snapshot;
    final theme = DevtoolsTheme.of(context);
    final colors = theme.colors;
    final error = s.state.errorOrNull;
    final updatedAt = query.dataUpdatedAt;
    final observers = s.observerCount;
    final editable = controller.canEditSelected;
    final status = query.status.name;
    final details = [
      '$observers ${observers == 1 ? 'observer' : 'observers'}',
      if (updatedAt != null) 'updated ${updatedAt.fmtDateTime()}',
      if (s.isInfinite) 'infinite',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(query.label, style: theme.text.code),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(children: [
            TextSpan(
              text: '${status[0].toUpperCase()}${status.substring(1)}',
              style: TextStyle(
                color: queryStatusColor(query.status, colors),
                fontWeight: FontWeight.w600,
              ),
            ),
            TextSpan(text: ' · ${details.join(' · ')}'),
          ]),
          style: theme.text.bodyMuted,
        ),
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(
            '$error',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.text.body.copyWith(color: colors.statusError),
          ),
        ],
        const SizedBox(height: 10),
        _Actions(
          children: [
            InspectorActionButton(
              label: 'Invalidate',
              icon: LucideIcons.circleAlert,
              accentColor: colors.surfaceStrong,
              onTap: controller.invalidate,
            ),
            if (editable) ...[
              InspectorActionButton(
                label: 'Reset',
                icon: LucideIcons.rotateCcw,
                accentColor: colors.surfaceStrong,
                onTap: controller.reset,
              ),
              InspectorActionButton(
                label: 'Remove',
                icon: LucideIcons.trash2,
                accentColor: colors.danger,
                onTap: controller.remove,
              ),
              // Debug triggers: one way in, one way out.
              if (controller.canRestoreSelected)
                InspectorActionButton(
                  label: 'Restore',
                  icon: LucideIcons.undo2,
                  accentColor: colors.accent,
                  onTap: controller.restore,
                )
              else ...[
                InspectorActionButton(
                  label: 'Trigger loading',
                  icon: LucideIcons.loader,
                  accentColor: colors.surfaceRaised,
                  onTap: controller.triggerLoading,
                ),
                InspectorActionButton(
                  label: 'Trigger error',
                  icon: LucideIcons.circleX,
                  accentColor: colors.surfaceRaised,
                  onTap: controller.triggerError,
                ),
              ],
            ],
          ],
        ),
        if (controller.actionNotice case final notice?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              notice,
              style: theme.text.small.copyWith(color: colors.warning),
            ),
          ),
      ],
    );
  }
}

/// The cached data, converted only while this tab is shown. JSON data is
/// editable in place; anything else is read only, with the reason.
class _DataTab extends StatelessWidget {
  const _DataTab({
    required this.query,
    required this.controller,
    required this.explorer,
  });

  final QueryView query;
  final QueriesController controller;
  final JsonExplorerController explorer;

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    final data = query.snapshot.state.dataOrNull;
    final toJson = query.snapshot.options?.toJson;
    // A toJson option that returns another object shows another shape than
    // the cached data: an edit at a shown path could land on another key.
    final shaped = _isShaped(data, toJson);
    final limit = data == null || query.snapshot.isInfinite || shaped
        ? null
        : jsonEditLimit(data);
    final editable =
        !query.snapshot.isInfinite && data != null && !shaped && limit == null;
    final hint = editable
        ? 'Select a value to copy or edit it. Edits change the cache only, '
            'not the server.'
        : data == null || query.snapshot.isInfinite
            ? null
            : shaped
                ? "Read only: shown through the query's toJson option."
                : switch (limit!) {
                    JsonEditLimit.tooLarge =>
                      'Read only: too large to edit safely (over 20,000 '
                          'values).',
                    JsonEditLimit.tooDeep =>
                      'Read only: nested deeper than 64 levels.',
                    JsonEditLimit.typed => data is Map || data is Iterable
                        ? 'Read only: contains values that are not JSON, '
                            'such as models or dates. Only maps, lists and '
                            'primitives can be edited.'
                        : 'Read only: ${data.runtimeType} is not JSON data. '
                            'If it shows as text, give it a toJson() or a '
                            'toJson option to see its fields.',
                  };

    return Padding(
      padding: [8, 12].edgeInsetsVH,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(hint, style: theme.text.smallMuted),
            ),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: 8.edgeInsetsA,
              decoration: BoxDecoration(
                color: theme.colors.scrim,
                borderRadius: 8.borderRadiusA,
              ),
              child: JsonExplorer(
                key: ValueKey(query.id),
                data: data,
                convert: (data) => toInspectable(
                  data,
                  toJson: query.snapshot.options?.toJson,
                ),
                controller: explorer,
                virtualized: true,
                onEdit: editable ? controller.editSelectedData : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Effective options of the last fetch, and the cache timestamps. A value
/// equal to the client default is greyed and marked "default".
class _OptionsTab extends StatelessWidget {
  const _OptionsTab({required this.query, required this.defaults});

  final QueryView query;

  /// The client whose `defaultOptions` the values are compared with.
  final QoraClient defaults;

  @override
  Widget build(BuildContext context) {
    final s = query.snapshot;
    final o = s.options;
    final d = defaults.config.defaultOptions;
    final theme = DevtoolsTheme.of(context);
    final staleAt = query.staleAt;
    final updatedAt = query.dataUpdatedAt;

    Widget row(String label, Object? value, Object? byDefault) {
      final isDefault = value == byDefault;
      final text = value is Duration ? _duration(value) : '${value ?? '-'}';
      return InspectorMetaRow(
        '$label:',
        isDefault ? '$text (default)' : text,
        valueColor:
            isDefault ? theme.colors.textDisabled : theme.colors.textPrimary,
      );
    }

    return ListView(
      padding: 12.edgeInsetsA,
      children: [
        InspectorSection(
          label: 'Options',
          child: o == null
              ? Text(
                  'Known after the first fetch.',
                  style: theme.text.bodyMuted,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    row('Stale time', o.staleTime, d.staleTime),
                    row('GC time', o.gcTime, d.gcTime),
                    row('Retry count', o.retryCount, d.retryCount),
                    row('Retry delay', o.retryDelay, d.retryDelay),
                    row(
                      'Network mode',
                      o.networkMode.name,
                      d.networkMode.name,
                    ),
                    row(
                      'Refetch on window focus',
                      o.refetchOnWindowFocus,
                      d.refetchOnWindowFocus,
                    ),
                    row(
                      'Refetch on reconnect',
                      o.refetchOnReconnect,
                      d.refetchOnReconnect,
                    ),
                    row(
                      'Refetch interval',
                      o.refetchInterval,
                      d.refetchInterval,
                    ),
                    row(
                      'Keep previous data',
                      o.keepPreviousData,
                      d.keepPreviousData,
                    ),
                    row(
                      'Structural sharing',
                      o.structuralSharing,
                      d.structuralSharing,
                    ),
                    row('Enabled', o.enabled, d.enabled),
                    if (o.providesTags case final tags? when tags.isNotEmpty)
                      InspectorMetaRow('Tags:', tags.join(', ')),
                  ],
                ),
        ),
        InspectorSection(
          label: 'Cache',
          showDivider: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InspectorMetaRow('Created at:', s.createdAt.fmtDateTime()),
              if (updatedAt != null)
                InspectorMetaRow('Data updated at:', updatedAt.fmtDateTime()),
              if (staleAt != null)
                InspectorMetaRow('Stale at:', staleAt.fmtDateTime()),
              InspectorMetaRow('GC time:', _duration(s.gcTime)),
              if (s.gcAt case final gcAt?)
                InspectorMetaRow('GC at:', gcAt.fmtDateTime()),
            ],
          ),
        ),
      ],
    );
  }
}

/// The timeline filtered to the selected query.
class _HistoryTab extends StatelessWidget {
  const _HistoryTab({required this.query});

  final QueryView query;

  @override
  Widget build(BuildContext context) {
    final events =
        context.watchPanel<TimelineNotifier>().eventsFor(query.id.key);
    if (events.isEmpty) {
      return const EmptyState(
        message: 'No events for this query yet. The timeline keeps the last '
            '200 events.',
      );
    }
    return ListView.separated(
      itemCount: events.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) => TimelineEventRow(event: events[i]),
    );
  }
}

String _duration(Duration d) {
  if (d.inMilliseconds < 1000) return '${d.inMilliseconds}ms';
  if (d.inSeconds < 120) return '${d.inSeconds}s';
  if (d.inMinutes < 120) return '${d.inMinutes}min';
  return '${d.inHours}h';
}

// Per data object and toJson, so a serializer runs once per value, not once
// per rebuild. Values an Expando cannot hold (records, primitives) are
// computed each time.
final _shapedCache = Expando<Map<Function, bool>>('shaped');

bool _isShaped(Object? data, Object? Function(Object?)? toJson) {
  if (toJson == null || data == null) return false;
  bool compute() {
    try {
      return !identical(toJson(data), data);
    } catch (_) {
      return false; // toInspectable falls back to the data itself.
    }
  }

  if (data is num || data is String || data is bool || data is Record) {
    return compute();
  }
  final byToJson = _shapedCache[data] ??= {};
  return byToJson[toJson] ??= compute();
}
