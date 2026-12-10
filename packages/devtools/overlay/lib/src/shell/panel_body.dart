import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qora_devtools_overlay/src/features/mutations/mutation_inspector_notifier.dart';
import 'package:qora_devtools_overlay/src/features/queue/mutation_queue_notifier.dart';
import 'package:qora_devtools_overlay/src/features/queries/queries_controller.dart';
import 'package:qora_devtools_overlay/src/shell/inspector_panel.dart';
import 'package:qora_devtools_overlay/src/shell/panel_layout.dart';
import 'package:qora_devtools_overlay/src/shell/left_panel.dart';
import 'package:qora_devtools_overlay/src/features/timeline/timeline_tab.dart';
import 'package:qora_devtools_overlay/src/design/panel_scope.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';
import 'package:qora_devtools_overlay/src/design/responsive.dart';
import 'package:qora_devtools_overlay/src/features/queries/query_search_focus.dart';

class PanelBody extends StatefulWidget {
  const PanelBody({super.key});

  @override
  State<PanelBody> createState() => _PanelBodyState();
}

class _PanelBodyState extends State<PanelBody> {
  PanelScreen _mobileScreen = PanelScreen.list;

  InspectorKind _inspector = InspectorKind.query;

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

  @override
  void dispose() {
    _search?.removeListener(_onSearch);
    super.dispose();
  }

  // The search field lives in the list: bring it back on a phone.
  void _onSearch() => setState(() {
        _mobileScreen = PanelScreen.list;
        _inspector = InspectorKind.query;
      });

  void _showInspector(InspectorKind kind) {
    final isMobile = MediaQuery.sizeOf(context).width < kMobileBreakpoint;
    setState(() {
      _inspector = kind;
      if (isMobile) _mobileScreen = PanelScreen.inspector;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PanelLayout(
      currentScreen: _mobileScreen,
      onNavigate: (s) => setState(() => _mobileScreen = s),

      // ── Col 1 : Queries / Mutations / Queue lists ────────────────────────
      listColumn: LeftPanel(
        onTabChanged: (index) => setState(
          () => _inspector = InspectorKind.values[index],
        ),
        onQueryTap: (query) {
          context.readPanel<QueriesController>().select(query.id);
          _showInspector(InspectorKind.query);
        },
        onMutationTap: (mutation) {
          context.readPanel<MutationInspectorNotifier>().select(mutation);
          _showInspector(InspectorKind.mutation);
        },
        onQueueEntryTap: (entry) {
          context.readPanel<MutationQueueNotifier>().select(entry);
          _showInspector(InspectorKind.queue);
        },
      ),

      // ── Col 2 : Inspector of the selection ───────────────────────────────
      inspectorColumn: InspectorPanel(kind: _inspector),

      // ── Col 3 : Timeline ─────────────────────────────────────────────────
      secondaryColumn: DefaultTabController(
        length: 1,
        child: Column(children: [
          SizedBox(
            height: math.max(DevtoolsSpacing.tabHeight, context.tapTarget),
            child: TabBar(
              indicatorSize: TabBarIndicatorSize.tab,
              tabs: const [Tab(text: 'Timeline')],
              labelStyle: DevtoolsTheme.of(context).text.tab,
            ),
          ),
          const Expanded(child: TimelineTab()),
        ]),
      ),
    );
  }
}
