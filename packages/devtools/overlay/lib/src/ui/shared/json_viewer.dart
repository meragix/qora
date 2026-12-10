import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/source/inspectable.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_colors.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_typography.dart';

class _C {
  static const null_ = DevtoolsColors.accent;
  static const string_ = DevtoolsColors.green400;
  static const number_ = DevtoolsColors.blue400;
  static const bool_ = DevtoolsColors.orange400;
  static const key_ = DevtoolsColors.cyan400;
  static const bracket_ = DevtoolsColors.zinc500;
  static const chevron_ = DevtoolsColors.zinc500;
}

/// Longest string shown in full; longer ones are cut, the copy button keeps
/// the whole value.
const _maxStringPreview = 500;

const _lineHeight = 20.0;
const _indent = 14.0;

/// Deeper lines keep this indent and show their depth instead, so deep data
/// never pushes its text out of a narrow panel.
const _maxIndentDepth = 12;

/// A collapsible tree of any value: maps, lists, primitives, or model
/// objects converted with [toJson] or their own `toJson()`.
///
/// The value is converted once per [data] change, and the tree is flattened
/// to the lines currently visible: collapsed branches are never walked.
/// With [virtualized], the lines render in a lazy list that needs a bounded
/// height; a 10,000-item list then builds only the lines on screen.
/// Without it, they render in a column, for small values inside a scroll
/// view.
class JsonViewer extends StatefulWidget {
  const JsonViewer({
    super.key,
    required this.data,
    this.toJson,
    this.autoExpandDepth = 1,
    this.virtualized = false,
  });

  /// The value to show.
  final Object? data;

  /// Converts a model object, usually the query's `QoraOptions.toJson`.
  final Object? Function(Object?)? toJson;

  /// Levels expanded on first render.
  final int autoExpandDepth;

  /// Whether to render in a lazy list (needs a bounded height).
  final bool virtualized;

  @override
  State<JsonViewer> createState() => _JsonViewerState();
}

class _JsonViewerState extends State<JsonViewer> {
  late Object? _value;
  final _expanded = <String>{};
  final _collapsed = <String>{};
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _value = toInspectable(widget.data, toJson: widget.toJson);
  }

  @override
  void didUpdateWidget(JsonViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.data, widget.data)) {
      _value = toInspectable(widget.data, toJson: widget.toJson);
    }
  }

  bool _isOpen(String path, int depth) {
    if (_expanded.contains(path)) return true;
    if (_collapsed.contains(path)) return false;
    return depth < widget.autoExpandDepth;
  }

  void _toggle(String path, int depth) {
    setState(() {
      if (_isOpen(path, depth)) {
        _expanded.remove(path);
        _collapsed.add(path);
      } else {
        _collapsed.remove(path);
        _expanded.add(path);
      }
    });
  }

  /// Length-prefixed so a key containing the separator cannot collide with
  /// a nested path.
  static String _child(String path, String key) => '$path/${key.length}:$key';

  List<_Line> _flatten() {
    final lines = <_Line>[];
    void visit(Object? value, int depth, String? key, String path, bool last) {
      if (value is Map || value is List) {
        final isList = value is List;
        final length = isList ? value.length : (value as Map).length;
        final open = isList ? '[' : '{';
        final close = isList ? ']' : '}';
        if (length == 0) {
          lines.add(_Line.leaf(depth, key, '$open$close', _C.bracket_, last));
          return;
        }
        if (!_isOpen(path, depth)) {
          lines.add(_Line.branch(
            depth,
            key,
            '$open $length ${isList ? 'items' : 'keys'} $close',
            path,
            open: false,
            last: last,
          ));
          return;
        }
        lines.add(_Line.branch(depth, key, open, path, open: true, last: true));
        if (isList) {
          for (var i = 0; i < length; i++) {
            visit(
                value[i], depth + 1, '$i', _child(path, '$i'), i == length - 1);
          }
        } else {
          final entries = (value as Map).entries.toList();
          for (var i = 0; i < entries.length; i++) {
            final e = entries[i];
            visit(e.value, depth + 1, '${e.key}', _child(path, '${e.key}'),
                i == entries.length - 1);
          }
        }
        lines.add(_Line.leaf(depth, null, close, _C.bracket_, last));
        return;
      }
      final (text, color) = switch (value) {
        null => ('null', _C.null_),
        bool() => ('$value', _C.bool_),
        num() => ('$value', _C.number_),
        String() => (
            '"${value.length > _maxStringPreview ? '${value.substring(0, _maxStringPreview)}…' : value}"',
            _C.string_,
          ),
        _ => ('$value', _C.string_),
      };
      lines.add(_Line.leaf(depth, key, text, color, last));
    }

    visit(_value, 0, null, '', true);
    return lines;
  }

  void _copy() =>
      Clipboard.setData(ClipboardData(text: jsonViewerCopyText(_value)));

  Widget _buildLine(_Line line) {
    final style = DevtoolsTypography.code;
    final content = Text.rich(
      TextSpan(
        children: [
          if (line.depth > _maxIndentDepth)
            TextSpan(
              text: '${line.depth} ',
              style: style.copyWith(color: _C.chevron_),
            ),
          if (line.key != null)
            TextSpan(
              text: '${line.key}: ',
              style: style.copyWith(color: _C.key_),
            ),
          TextSpan(text: line.text, style: style.copyWith(color: line.color)),
          if (!line.last) TextSpan(text: ',', style: style),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    );
    final path = line.path;
    return SizedBox(
      height: _lineHeight,
      child: Padding(
        padding: EdgeInsets.only(
          left: (line.depth > _maxIndentDepth ? _maxIndentDepth : line.depth) *
              _indent,
        ),
        child: Row(
          children: [
            if (path != null)
              GestureDetector(
                onTap: () => _toggle(path, line.depth),
                child: Icon(
                  line.open
                      ? LucideIcons.chevronDown
                      : LucideIcons.chevronRight,
                  size: 14,
                  color: _C.chevron_,
                ),
              )
            else
              const SizedBox(width: 14),
            const SizedBox(width: 2),
            Expanded(
              child: path == null
                  ? content
                  : GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _toggle(path, line.depth),
                      child: content,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lines = _flatten();
    final body = widget.virtualized
        ? ListView.builder(
            itemExtent: _lineHeight,
            itemCount: lines.length,
            itemBuilder: (_, i) => _buildLine(lines[i]),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [for (final line in lines) _buildLine(line)],
          );

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Stack(
        children: [
          body,
          if (_value != null && _hovered)
            Positioned(
              top: 0,
              right: 0,
              child: GestureDetector(
                onTap: _copy,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: DevtoolsColors.zinc800,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: DevtoolsColors.zinc700),
                  ),
                  child: const Icon(
                    LucideIcons.copy,
                    size: 12,
                    color: DevtoolsColors.textMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One visible line of the tree.
class _Line {
  _Line.leaf(this.depth, this.key, this.text, this.color, this.last)
      : path = null,
        open = false;

  _Line.branch(
    this.depth,
    this.key,
    this.text,
    this.path, {
    required this.open,
    required this.last,
  }) : color = _C.bracket_;

  final int depth;
  final String? key;
  final String text;
  final Color color;

  /// Set on lines that expand or collapse a branch.
  final String? path;
  final bool open;
  final bool last;
}

/// The text the copy button puts on the clipboard. Values JSON cannot
/// encode, such as `NaN`, are written with `toString()` instead of throwing.
@visibleForTesting
String jsonViewerCopyText(Object? value) =>
    JsonEncoder.withIndent('  ', (v) => v.toString()).convert(value);
