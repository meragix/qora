import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qora_devtools_overlay/src/model/data_edit.dart';
import 'package:qora_devtools_overlay/src/source/inspectable.dart';
import 'package:qora_devtools_overlay/src/ui/theme/devtools_theme.dart';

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
    this.onEditLeaf,
  });

  /// The value to show.
  final Object? data;

  /// Converts a model object, usually the query's `QoraOptions.toJson`.
  final Object? Function(Object?)? toJson;

  /// Levels expanded on first render.
  final int autoExpandDepth;

  /// Whether to render in a lazy list (needs a bounded height).
  final bool virtualized;

  /// Makes leaf values editable: tapping one opens a field, and Enter calls
  /// this with the leaf's path (map keys and list indexes) and the parsed
  /// value. Returns why the edit was refused, or `null` once applied.
  final String? Function(List<Object> path, Object? value)? onEditLeaf;

  @override
  State<JsonViewer> createState() => _JsonViewerState();
}

class _JsonViewerState extends State<JsonViewer> {
  late Object? _value;
  final _expanded = <String>{};
  final _collapsed = <String>{};
  bool _hovered = false;

  /// Path of the leaf being edited, and why the last submit was refused.
  List<Object>? _editing;
  String? _editError;
  final _editText = TextEditingController();

  @override
  void dispose() {
    _editText.dispose();
    super.dispose();
  }

  void _startEdit(_Line line) => setState(() {
        _editing = line.editPath;
        _editError = null;
        final raw = line.raw;
        _editText.text = raw is String ? raw : jsonEncode(raw);
      });

  void _cancelEdit() => setState(() {
        _editing = null;
        _editError = null;
      });

  void _submitEdit(_Line line) {
    final Object? value;
    try {
      value = parseLeaf(_editText.text, line.raw);
    } on FormatException {
      setState(() => _editError = 'Enter a number, true, false, null or a '
          'quoted string.');
      return;
    }
    final error = widget.onEditLeaf?.call(line.editPath!, value);
    setState(() {
      _editError = error;
      if (error == null) _editing = null;
    });
  }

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
      // The open path may now point at another element (a list shrank):
      // writing the typed text there would edit the wrong value.
      _editing = null;
      _editError = null;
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

  List<_Line> _flatten(DevtoolsColorTokens colors) {
    final lines = <_Line>[];
    final editable = widget.onEditLeaf != null;
    void visit(
      Object? value,
      int depth,
      String? key,
      String path,
      bool last,
      List<Object> segs,
    ) {
      if (value is Map || value is List) {
        final isList = value is List;
        final length = isList ? value.length : (value as Map).length;
        final open = isList ? '[' : '{';
        final close = isList ? ']' : '}';
        if (length == 0) {
          lines.add(_Line.leaf(
              depth, key, '$open$close', colors.jsonPunctuation, last));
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
            color: colors.jsonPunctuation,
          ));
          return;
        }
        lines.add(_Line.branch(
          depth,
          key,
          open,
          path,
          open: true,
          last: true,
          color: colors.jsonPunctuation,
        ));
        if (isList) {
          for (var i = 0; i < length; i++) {
            visit(value[i], depth + 1, '$i', _child(path, '$i'),
                i == length - 1, [...segs, i]);
          }
        } else {
          final entries = (value as Map).entries.toList();
          for (var i = 0; i < entries.length; i++) {
            final e = entries[i];
            visit(e.value, depth + 1, '${e.key}', _child(path, '${e.key}'),
                i == entries.length - 1, [...segs, '${e.key}']);
          }
        }
        lines.add(_Line.leaf(depth, null, close, colors.jsonPunctuation, last));
        return;
      }
      final (text, color) = switch (value) {
        null => ('null', colors.jsonNull),
        bool() => ('$value', colors.jsonBool),
        num() => ('$value', colors.jsonNumber),
        String() => (
            '"${value.length > _maxStringPreview ? '${value.substring(0, _maxStringPreview)}…' : value}"',
            colors.jsonString,
          ),
        _ => ('$value', colors.jsonString),
      };
      lines.add(_Line.leaf(
        depth,
        key,
        text,
        color,
        last,
        // JSON has no NaN or Infinity, so they cannot be typed back.
        editPath:
            editable && !(value is double && !value.isFinite) ? segs : null,
        raw: value,
      ));
    }

    visit(_value, 0, null, '', true, const []);
    return lines;
  }

  void _copy() =>
      Clipboard.setData(ClipboardData(text: jsonViewerCopyText(_value)));

  Widget _buildLine(_Line line, DevtoolsThemeData theme) {
    final colors = theme.colors;
    final style = theme.text.code;
    final content = Text.rich(
      TextSpan(
        children: [
          if (line.depth > _maxIndentDepth)
            TextSpan(
              text: '${line.depth} ',
              style: style.copyWith(color: colors.jsonPunctuation),
            ),
          if (line.key != null)
            TextSpan(
              text: '${line.key}: ',
              style: style.copyWith(color: colors.jsonKey),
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
    final editPath = line.editPath;
    final Widget leaf;
    if (editPath != null && listEquals(editPath, _editing)) {
      leaf = Row(
        children: [
          if (line.key != null)
            Text('${line.key}: ', style: style.copyWith(color: colors.jsonKey)),
          Expanded(
            child: TextField(
              controller: _editText,
              autofocus: true,
              style: style.copyWith(color: colors.textPrimary),
              cursorHeight: 12,
              decoration: InputDecoration(
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(
                    color: _editError == null ? colors.accent : colors.danger,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(
                    color: _editError == null ? colors.accent : colors.danger,
                  ),
                ),
              ),
              onSubmitted: (_) => _submitEdit(line),
              onTapOutside: (_) => _cancelEdit(),
            ),
          ),
        ],
      );
    } else if (editPath != null) {
      leaf = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _startEdit(line),
        child: content,
      );
    } else {
      leaf = content;
    }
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
                  color: colors.jsonPunctuation,
                ),
              )
            else
              const SizedBox(width: 14),
            const SizedBox(width: 2),
            Expanded(
              child: path == null
                  ? leaf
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
    final theme = DevtoolsTheme.of(context);
    final colors = theme.colors;
    final lines = _flatten(colors);
    final body = widget.virtualized
        ? ListView.builder(
            itemExtent: _lineHeight,
            itemCount: lines.length,
            itemBuilder: (_, i) => _buildLine(lines[i], theme),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [for (final line in lines) _buildLine(line, theme)],
          );

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Stack(
        children: [
          body,
          // Fixed line heights leave no room under the field: the reason a
          // submit was refused shows as a banner instead.
          if (_editError case final error?)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(6),
                color: colors.surfaceRaised,
                child: Text(
                  error,
                  style: theme.text.small.copyWith(color: colors.danger),
                ),
              ),
            ),
          if (_value != null && _hovered)
            Positioned(
              top: 0,
              right: 0,
              child: GestureDetector(
                onTap: _copy,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: colors.surfaceRaised,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: colors.border),
                  ),
                  child: Icon(
                    LucideIcons.copy,
                    size: 12,
                    color: colors.textMuted,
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
  _Line.leaf(
    this.depth,
    this.key,
    this.text,
    this.color,
    this.last, {
    this.editPath,
    this.raw,
  })  : path = null,
        open = false;

  _Line.branch(
    this.depth,
    this.key,
    this.text,
    this.path, {
    required this.open,
    required this.last,
    required this.color,
  })  : editPath = null,
        raw = null;

  final int depth;
  final String? key;
  final String text;
  final Color color;

  /// Set on lines that expand or collapse a branch.
  final String? path;
  final bool open;
  final bool last;

  /// Set on editable leaves: where the value sits, and the value itself.
  final List<Object>? editPath;
  final Object? raw;
}

/// The text the copy button puts on the clipboard. Values JSON cannot
/// encode, such as `NaN`, are written with `toString()` instead of throwing.
@visibleForTesting
String jsonViewerCopyText(Object? value) =>
    JsonEncoder.withIndent('  ', (v) => v.toString()).convert(value);
