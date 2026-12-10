import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/features/settings/devtools_settings.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_controller.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_row.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_search_bar.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/components/empty_state.dart';
import 'package:qora_devtools_overlay/src/design/num_ext.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_search_focus.dart';

/// The list of cached queries, read from [QueriesController].
class QueriesTab extends StatefulWidget {
  final void Function(QueryView) onQueryTap;

  const QueriesTab({super.key, required this.onQueryTap});

  @override
  State<QueriesTab> createState() => _QueriesTabState();
}

class _QueriesTabState extends State<QueriesTab> {
  final TextEditingController _controller = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watchPanel<QueriesController>();
    final queries = controller.queries;
    final selectedId = controller.selectedId;

    if (queries.isEmpty) {
      return const EmptyState(
        message: 'No queries in the cache. Queries appear here when a widget '
            'or fetchQuery creates them.',
      );
    }

    final settings = context.watchPanel<DevtoolsSettings>();
    final filtered = arrangeQueries(
      queries,
      search: _search,
      statuses: settings.statuses,
      hideInactive: settings.hideInactive,
      sort: settings.sort,
      descending: settings.descending,
    );

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: QuerySearchBar(
                controller: _controller,
                focusNode: context.readPanel<QuerySearchFocus>().node,
                onChanged: (s) => setState(() => _search = s),
              ),
            ),
            const _SortMenu(),
          ],
        ),
        if (filtered.isEmpty)
          Padding(
            padding: 32.edgeInsetsA,
            child: EmptyState(
              message: _search.isEmpty
                  ? 'No queries match the filters.'
                  : 'No queries match "$_search".',
            ),
          ),
        Expanded(
          child: ListView.separated(
            itemCount: filtered.length,
            separatorBuilder: (_, __) =>
                Divider(height: DevtoolsSpacing.borderWidth),
            itemBuilder: (_, i) {
              final query = filtered[i];
              return QueryRow(
                key: ValueKey(query.id),
                query: query,
                onTap: () => widget.onQueryTap(query),
                isSelected: selectedId == query.id,
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Picks the order of the list.
class _SortMenu extends StatelessWidget {
  const _SortMenu();

  static const _labels = {
    QuerySort.status: 'Status',
    QuerySort.updated: 'Last updated',
    QuerySort.key: 'Key',
  };

  @override
  Widget build(BuildContext context) {
    final settings = context.watchPanel<DevtoolsSettings>();
    final theme = DevtoolsTheme.of(context);
    Widget check(bool on) => Icon(
          on ? LucideIcons.check : null,
          size: 14,
          color: theme.colors.accent,
        );
    return MenuAnchor(
      menuChildren: [
        for (final sort in QuerySort.values)
          MenuItemButton(
            // Focus in the menu: Escape then closes the menu, not the panel.
            autofocus: sort == QuerySort.values.first,
            leadingIcon: check(settings.sort == sort),
            onPressed: () => settings.sort = sort,
            child: Text(_labels[sort]!, style: theme.text.body),
          ),
        const Divider(height: 1),
        MenuItemButton(
          leadingIcon: check(settings.descending),
          onPressed: () => settings.descending = !settings.descending,
          child: Text('Reverse order', style: theme.text.body),
        ),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: 'Sort: ${_labels[settings.sort]}',
        icon: Icon(
          settings.descending
              ? LucideIcons.arrowUpWideNarrow
              : LucideIcons.arrowDownWideNarrow,
          size: 16,
        ),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}
