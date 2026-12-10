import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/model/query_view.dart';
import 'package:qora_devtools_overlay/src/source/queries_controller.dart';
import 'package:qora_devtools_overlay/src/ui/panel/list/queries/query_row.dart';
import 'package:qora_devtools_overlay/src/ui/panel/list/queries/query_search_bar.dart';
import 'package:qora_devtools_overlay/src/ui/shared/empty_state.dart';
import 'package:qora_devtools_overlay/src/ui/shared/num_ext.dart';
import 'package:qora_devtools_overlay/src/ui/shared/panel_section.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_spacing.dart';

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
    if (context.watch<QoraClient?>() == null) {
      return const EmptyState(
        message: 'Pass client: to the overlay to see the queries.',
      );
    }
    final controller = context.watch<QueriesController>();
    final queries = controller.queries;
    final selectedId = controller.selectedId;

    if (queries.isEmpty) {
      return const EmptyState(message: 'No queries yet');
    }

    final filtered = _search.isEmpty
        ? queries
        : [
            for (final q in queries)
              if (q.label.toLowerCase().contains(_search)) q,
          ];

    return Column(
      children: [
        PanelSection(label: 'QUERIES (${filtered.length})'),
        QuerySearchBar(
          controller: _controller,
          onChanged: (s) => setState(() => _search = s.toLowerCase()),
        ),
        if (filtered.isEmpty)
          Padding(
            padding: 32.edgeInsetsA,
            child: EmptyState(message: 'No queries match "$_search".'),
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
