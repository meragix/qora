import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/design/components/empty_state.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/features/timeline/timeline_notifier.dart';
import 'package:qora_devtools_overlay/src/features/timeline/timeline_tab.dart';

/// The timeline filtered to one query, for its History tab. The only part
/// of the timeline feature other features use.
class QueryHistory extends StatelessWidget {
  /// Shows the events of the query whose encoded key is [queryKey].
  const QueryHistory({super.key, required this.queryKey});

  /// The JSON-encoded key, as trackers report it.
  final String queryKey;

  @override
  Widget build(BuildContext context) {
    final events = context.watchPanel<TimelineNotifier>().eventsFor(queryKey);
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
