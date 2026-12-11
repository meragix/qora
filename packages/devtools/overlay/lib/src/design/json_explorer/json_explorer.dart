import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/explorer_controller.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_tree.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/node_detail.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_spacing.dart';
import 'package:qora_devtools_overlay/src/design/theme/devtools_theme.dart';

/// Signature of a leaf edit: the leaf's path (map keys and list indexes)
/// and the parsed value. Returns why the edit was refused, or `null` once
/// applied.
typedef JsonEditCallback = String? Function(List<Object> path, Object? value);

/// Row height: the WCAG 2.2 AA minimum target with a mouse, roomier on
/// touch screens. Rows span the whole width, so only their height is
/// small; a 48 dp row would make a data tree unusable on a phone.
double jsonRowHeight(TargetPlatform platform) => switch (platform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia =>
        32,
      _ => 24,
    };

const _indent = 14.0;

/// Deeper rows keep this indent and show their depth instead, so deep data
/// never pushes its text out of a narrow panel.
const _maxIndentDepth = 12;

/// Longest leaf preview in a row; the detail bar shows the whole value.
const _maxPreview = 200;

/// An explorer for JSON-like data: a tree with search, copy of any value or
/// path, keyboard navigation, and in-place editing of leaves.
///
/// Tapping a row selects it and shows it in a detail bar under the tree,
/// with its full value and actions; nothing is edited by a stray tap. The
/// tree is flattened to the rows on screen: closed branches are never
/// walked, and a large list or map opens in ranges of [jsonChunkSize].
///
/// [data] goes through [convert] once per change (the overlay passes its
/// `toInspectable`, which turns models into maps); the explorer itself
/// only knows maps, lists and primitives.
class JsonExplorer extends StatefulWidget {
  /// Creates an explorer.
  const JsonExplorer({
    super.key,
    required this.data,
    this.convert,
    this.controller,
    this.virtualized = false,
    bool? showToolbar,
    this.onEdit,
    this.autoExpandDepth = 0,
  }) : showToolbar = showToolbar ?? virtualized;

  /// The value to show.
  final Object? data;

  /// Turns [data] into maps, lists and primitives.
  final Object? Function(Object? data)? convert;

  /// Keeps open branches, search and drafts across rebuilds of this widget.
  /// Without one, the explorer owns its state and loses it when disposed.
  final JsonExplorerController? controller;

  /// Renders the rows in a lazy list, which needs a bounded height.
  /// Without it they render in a column, for small values inside a scroll
  /// view.
  final bool virtualized;

  /// Shows the search field and the expand, collapse and copy buttons.
  /// Defaults to [virtualized].
  final bool showToolbar;

  /// Makes leaves editable from the detail bar.
  final JsonEditCallback? onEdit;

  /// Levels open on first render when the explorer owns its controller.
  final int autoExpandDepth;

  @override
  State<JsonExplorer> createState() => _JsonExplorerState();
}

class _JsonExplorerState extends State<JsonExplorer> {
  JsonExplorerController? _ownController;
  final _scroll = ScrollController();
  final _focus = FocusNode(debugLabel: 'JsonExplorer');
  final _searchFocus = FocusNode(debugLabel: 'JsonExplorer search');
  late final TextEditingController _searchText;
  String? _shownSelection;
  String? _copied;
  bool _wasEditing = false;

  // Set by build: Cmd or Ctrl+F only applies when the search field is on
  // screen.
  bool _toolbarBuilt = false;

  JsonExplorerController get _controller =>
      widget.controller ??
      (_ownController ??=
          JsonExplorerController(autoExpandDepth: widget.autoExpandDepth));

  @override
  void initState() {
    super.initState();
    _controller.attach(_convert(widget.data), owner: this);
    _controller.addListener(_onChange);
    _searchText = TextEditingController(text: _controller.query);
    _shownSelection = _controller.selectedId;
    _wasEditing = _controller.editing;
  }

  @override
  void didUpdateWidget(JsonExplorer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      final old = oldWidget.controller ?? _ownController;
      old?.removeListener(_onChange);
      if (old != null && identical(old, oldWidget.controller)) {
        old.detach(this);
      }
      _controller.addListener(_onChange);
      _searchText.text = _controller.query;
    }
    if (!identical(oldWidget.data, widget.data) ||
        !identical(oldWidget.controller, widget.controller)) {
      _controller.attach(_convert(widget.data), owner: this);
      // attach may close an edit without notifying.
      _wasEditing = _controller.editing;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onChange);
    // A controller kept by the parent outlives this widget: let it drop the
    // converted tree until the next explorer attaches.
    widget.controller?.detach(this);
    _ownController?.dispose();
    _scroll.dispose();
    _focus.dispose();
    _searchFocus.dispose();
    _searchText.dispose();
    super.dispose();
  }

  Object? _convert(Object? data) {
    final convert = widget.convert;
    return convert == null ? data : convert(data);
  }

  void _onChange() {
    if (!mounted) return;
    setState(() {});
    // Back to the tree after a save or a cancel, so the keyboard keeps
    // working without a click.
    final editing = _controller.editing;
    if (_wasEditing && !editing) {
      // After the editor is gone, and only if focus did not go elsewhere
      // (the search field, another widget).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final primary = FocusManager.instance.primaryFocus;
        if (mounted && (primary == null || primary is FocusScopeNode)) {
          _focus.requestFocus();
        }
      });
    }
    _wasEditing = editing;
    final selected = _controller.selectedId;
    if (selected != _shownSelection) {
      _shownSelection = selected;
      _copied = null;
      if (selected != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(selected));
      }
    }
  }

  // Rows of the last build, reused by keyboard handling and reveal until
  // the controller changes.
  List<JsonRow>? _rowsCache;
  (JsonExplorerController, int)? _rowsKey;

  List<JsonRow> _rows() {
    final key = (_controller, _controller.revision);
    if (_rowsCache == null || _rowsKey != key) {
      _rowsCache = flattenJson(_controller.root, isOpen: _controller.isOpen);
      _rowsKey = key;
    }
    return _rowsCache!;
  }

  /// Scrolls the lazy list so the row [id] is on screen.
  void _reveal(String id) {
    if (!mounted || !widget.virtualized || !_scroll.hasClients) return;
    final index = _rows().indexWhere((r) => r.id == id);
    if (index < 0) return;
    final height = jsonRowHeight(Theme.of(context).platform);
    final top = index * height;
    final position = _scroll.position;
    if (top < position.pixels) {
      _scroll.jumpTo(top);
    } else if (top + height > position.pixels + position.viewportDimension) {
      _scroll.jumpTo(
        (top + height - position.viewportDimension)
            .clamp(0, position.maxScrollExtent),
      );
    }
  }

  void _tapRow(JsonRow row) {
    _focus.requestFocus();
    if (row.expandable) _controller.toggle(row);
    _controller.select(row);
  }

  // ── Keyboard ───────────────────────────────────────────────────────────────

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (_controller.editing) return KeyEventResult.ignored;
    final rows = _rows();
    if (rows.isEmpty) return KeyEventResult.ignored;
    final index = rows.indexWhere((r) => r.id == _controller.selectedId);
    final row = index < 0 ? null : rows[index];

    void selectAt(int i) {
      final target = rows[i.clamp(0, rows.length - 1)];
      _controller.select(target);
    }

    if (key == LogicalKeyboardKey.arrowDown) {
      selectAt(index + 1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      selectAt(index < 0 ? 0 : index - 1);
    } else if (key == LogicalKeyboardKey.arrowRight && row != null) {
      if (row.expandable && !row.open) {
        _controller.toggle(row);
      } else if (row.open) {
        selectAt(index + 1);
      }
    } else if (key == LogicalKeyboardKey.arrowLeft && row != null) {
      if (row.open) {
        _controller.toggle(row);
      } else {
        // Up to the parent row.
        for (var i = index - 1; i >= 0; i--) {
          if (rows[i].depth < row.depth) {
            selectAt(i);
            break;
          }
        }
      }
    } else if (key == LogicalKeyboardKey.enter && row != null) {
      if (row.expandable) _controller.toggle(row);
    } else if (key == LogicalKeyboardKey.escape &&
        (_controller.selectedId != null || _controller.notice != null)) {
      _controller.clearSelection();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ── Copy ───────────────────────────────────────────────────────────────────

  void _copy(String text, String what) {
    Clipboard.setData(ClipboardData(text: text));
    setState(() => _copied = what);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final height = jsonRowHeight(Theme.of(context).platform);
    final rows = _rows();
    final controller = _controller;

    Widget rowAt(int i) => _Row(
          row: rows[i],
          height: height,
          selected: rows[i].id == controller.selectedId,
          match: controller.isMatch(rows[i].id),
          onTap: () => _tapRow(rows[i]),
          onToggle: () => controller.toggle(rows[i]),
        );

    final tree = widget.virtualized
        ? ListView.builder(
            controller: _scroll,
            itemExtent: height,
            itemCount: rows.length,
            itemBuilder: (_, i) => rowAt(i),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [for (var i = 0; i < rows.length; i++) rowAt(i)],
          );

    final showDetail =
        controller.selectedPath != null || controller.notice != null;
    final detail = NodeDetail(
      controller: controller,
      onEdit: widget.onEdit,
      copied: _copied,
      onCopy: _copy,
    );

    // The tree alone holds the key handler: keys typed in the search field
    // or the editor must reach them, not move the selection.
    final keyedTree = Focus(focusNode: _focus, onKeyEvent: _onKey, child: tree);

    Widget layout(double? maxHeight) {
      // The search field and its bottom gap.
      final toolbarHeight = context.tapTarget.clamp(32.0, 48.0) + 8;
      // Below this height the toolbar would leave no room for the tree.
      final toolbar =
          widget.showToolbar && (maxHeight ?? 96) >= toolbarHeight + 56;
      _toolbarBuilt = toolbar;
      final room = maxHeight == null
          ? null
          : math.max(0.0, maxHeight - (toolbar ? toolbarHeight : 0) - 8);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: widget.virtualized ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (toolbar)
            _Toolbar(
              controller: controller,
              searchText: _searchText,
              searchFocus: _searchFocus,
              onCopyAll: () => _copy(jsonCopyText(controller.root), 'all'),
              copiedAll: _copied == 'all',
            ),
          if (widget.virtualized) Expanded(child: keyedTree) else keyedTree,
          // Under 24 px of room the bar would be a sliver: skip it.
          // Under 24 px of room the bar would be a sliver: skip it, unless
          // an edit is open (removing it would drop focus and the keyboard,
          // which grows the area back, in a loop).
          if (showDetail && (room == null || room >= 24 || controller.editing))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              // On a short sheet the bar scrolls instead of pushing the
              // tree out: the tree keeps half of what the toolbar leaves.
              child: room == null
                  ? detail
                  : ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: room / 2),
                      child: SingleChildScrollView(child: detail),
                    ),
            ),
        ],
      );
    }

    // Above the whole explorer, so it works from the detail bar too; a text
    // field's own Ctrl+F (forward one character on macOS) still wins there.
    // Disabled while no search field shows, so the key reaches the app.
    return Shortcuts(
      shortcuts: widget.showToolbar
          ? const {
              SingleActivator(LogicalKeyboardKey.keyF, meta: true):
                  _FocusSearchIntent(),
              SingleActivator(LogicalKeyboardKey.keyF, control: true):
                  _FocusSearchIntent(),
            }
          : const {},
      child: Actions(
        actions: {_FocusSearchIntent: _FocusSearchAction(this)},
        child: widget.virtualized
            ? LayoutBuilder(
                builder: (context, constraints) =>
                    layout(constraints.maxHeight),
              )
            : layout(null),
      ),
    );
  }
}

class _FocusSearchIntent extends Intent {
  const _FocusSearchIntent();
}

class _FocusSearchAction extends Action<_FocusSearchIntent> {
  _FocusSearchAction(this._state);

  final _JsonExplorerState _state;

  @override
  bool isEnabled(_FocusSearchIntent intent) => _state._toolbarBuilt;

  @override
  Object? invoke(_FocusSearchIntent intent) {
    _state._searchFocus.requestFocus();
    return null;
  }
}

/// Search with match counter, expand and collapse all, copy all.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.controller,
    required this.searchText,
    required this.searchFocus,
    required this.onCopyAll,
    required this.copiedAll,
  });

  final JsonExplorerController controller;
  final TextEditingController searchText;
  final FocusNode searchFocus;
  final VoidCallback onCopyAll;
  final bool copiedAll;

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    final colors = theme.colors;
    final matches = controller.matches;
    final hasQuery = controller.query.trim().isNotEmpty;
    // The selection is pinned while editing.
    final canStep = matches.isNotEmpty && !controller.editing;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: context.tapTarget.clamp(32.0, 48.0),
              child: TextField(
                controller: searchText,
                focusNode: searchFocus,
                onChanged: controller.search,
                onSubmitted: (_) {
                  controller.nextMatch();
                  searchFocus.requestFocus();
                },
                style: theme.text.code.copyWith(color: colors.textPrimary),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: colors.inputBackground,
                  hintText: 'Search keys and values',
                  hintStyle: theme.text.small.copyWith(color: colors.textMuted),
                  prefixIcon: Icon(LucideIcons.search,
                      size: 14, color: colors.textMuted),
                  prefixIconConstraints:
                      const BoxConstraints(minWidth: 30, minHeight: 32),
                  suffixText: hasQuery
                      ? matches.isEmpty
                          ? 'No match'
                          : controller.matchIndex < 0
                              ? '${matches.length} found'
                              : '${controller.matchIndex + 1}/${matches.length}'
                      : null,
                  suffixStyle: theme.text.small.copyWith(
                    color: matches.isEmpty ? colors.danger : colors.textMuted,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          ExplorerIconButton(
            icon: LucideIcons.chevronUp,
            tooltip: 'Previous match',
            onTap: canStep ? controller.previousMatch : null,
          ),
          ExplorerIconButton(
            icon: LucideIcons.chevronDown,
            tooltip: 'Next match',
            onTap: canStep ? controller.nextMatch : null,
          ),
          ExplorerIconButton(
            icon: LucideIcons.chevronsUpDown,
            tooltip: 'Expand all',
            onTap: controller.expandAll,
          ),
          ExplorerIconButton(
            icon: LucideIcons.chevronsDownUp,
            tooltip: 'Collapse all',
            onTap: controller.collapseAll,
          ),
          ExplorerIconButton(
            icon: copiedAll ? LucideIcons.check : LucideIcons.copy,
            tooltip: copiedAll ? 'Copied' : 'Copy all as JSON',
            onTap: controller.root == null ? null : onCopyAll,
          ),
        ],
      ),
    );
  }
}

/// One row: indent, chevron, key and value preview.
class _Row extends StatelessWidget {
  const _Row({
    required this.row,
    required this.height,
    required this.selected,
    required this.match,
    required this.onTap,
    required this.onToggle,
  });

  final JsonRow row;
  final double height;
  final bool selected;
  final bool match;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = DevtoolsTheme.of(context);
    final colors = theme.colors;
    final style = theme.text.code;
    final (preview, color) = _preview(row, colors);
    final label = row.label;
    final depth = row.depth;

    final text = Text.rich(
      TextSpan(children: [
        if (depth > _maxIndentDepth)
          TextSpan(
            text: '$depth ',
            style: style.copyWith(color: colors.jsonPunctuation),
          ),
        if (label != null)
          TextSpan(
            text: row.kind == JsonRowKind.chunk ? label : '$label: ',
            style: style.copyWith(
              color: row.kind == JsonRowKind.chunk
                  ? colors.jsonPunctuation
                  : colors.jsonKey,
            ),
          ),
        if (preview.isNotEmpty)
          TextSpan(text: preview, style: style.copyWith(color: color)),
      ]),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    );

    final state =
        row.expandable ? (row.open ? ', expanded' : ', collapsed') : '';
    return Semantics(
      button: true,
      selected: selected,
      label: '${label ?? 'value'}: $preview$state',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected
            ? colors.rowSelected
            : match
                ? colors.accent.withValues(alpha: .14)
                : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.rowHover,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: EdgeInsets.only(
                left: 2 +
                    (depth > _maxIndentDepth ? _maxIndentDepth : depth) *
                        _indent,
                right: 4,
              ),
              child: Row(
                children: [
                  if (row.expandable)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onToggle,
                      child: SizedBox(
                        width: 18,
                        height: height,
                        child: Icon(
                          row.open
                              ? LucideIcons.chevronDown
                              : LucideIcons.chevronRight,
                          size: 13,
                          color: colors.jsonPunctuation,
                        ),
                      ),
                    )
                  else
                    const SizedBox(width: 18),
                  Expanded(child: text),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

(String, Color) _preview(JsonRow row, DevtoolsColorTokens colors) {
  final value = row.value;
  return switch (row.kind) {
    JsonRowKind.chunk => ('', colors.jsonPunctuation),
    JsonRowKind.map when row.childCount == 0 => ('{}', colors.jsonPunctuation),
    JsonRowKind.list when row.childCount == 0 => ('[]', colors.jsonPunctuation),
    JsonRowKind.map => (_plural(row.childCount, 'key'), colors.jsonPunctuation),
    JsonRowKind.list => (
        _plural(row.childCount, 'item'),
        colors.jsonPunctuation
      ),
    JsonRowKind.leaf => switch (value) {
        null => ('null', colors.jsonNull),
        bool() => ('$value', colors.jsonBool),
        num() => ('$value', colors.jsonNumber),
        final String s => ('"${_oneLine(s)}"', colors.jsonString),
        _ => ('$value', colors.jsonString),
      },
  };
}

String _plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';

/// A string preview on one line: newlines show as a return sign, and long
/// strings are cut.
String _oneLine(String s) {
  final flat = s.replaceAll('\n', '↵');
  return flat.length > _maxPreview
      ? '${flat.substring(0, _maxPreview)}…'
      : flat;
}

/// A compact icon button with a tooltip, a [TapTargetContext.tapTarget]
/// target and a semantics label; disabled when [onTap] is null.
class ExplorerIconButton extends StatelessWidget {
  /// Creates a button.
  const ExplorerIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  /// The icon.
  final IconData icon;

  /// What the button does, shown on hover and read by screen readers.
  final String tooltip;

  /// Called on tap; `null` disables the button.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = DevtoolsTheme.of(context).colors;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: tooltip,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            width: context.tapTarget,
            height: context.tapTarget,
            child: Icon(
              icon,
              size: 14,
              color: onTap == null ? colors.textDisabled : colors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
