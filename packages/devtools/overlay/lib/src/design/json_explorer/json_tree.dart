import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Children of a list or map shown at once; above this, they are grouped in
/// collapsible ranges (`[0 … 99]`), so opening a 10,000-item list adds 100
/// rows, not 10,000.
const jsonChunkSize = 100;

/// What a [JsonRow] shows.
enum JsonRowKind {
  /// A string, number, bool or null.
  leaf,

  /// A map, open or closed.
  map,

  /// A list, open or closed.
  list,

  /// A range of the children of a large list or map.
  chunk,
}

/// One visible row of a JSON explorer.
@immutable
class JsonRow {
  /// Creates a row.
  const JsonRow({
    required this.id,
    required this.kind,
    required this.depth,
    required this.label,
    required this.path,
    this.value,
    this.childCount = 0,
    this.open = false,
  });

  /// Stable identity of the node across rebuilds, for expansion, selection
  /// and search.
  final String id;

  /// What the row shows.
  final JsonRowKind kind;

  /// Nesting level; children of the root are at 0.
  final int depth;

  /// The map key, the list index, or the range of a chunk. `null` for a
  /// root that is a single value.
  final String? label;

  /// Map keys (strings) and list indexes (ints) from the root to the node.
  /// A chunk has the path of the list or map it splits.
  final List<Object> path;

  /// The node's value; `null` for a chunk.
  final Object? value;

  /// Entries of a map or list, or of the range of a chunk.
  final int childCount;

  /// Whether the branch shows its children.
  final bool open;

  /// Whether the row opens and closes.
  bool get expandable => kind != JsonRowKind.leaf && childCount > 0;
}

/// Flattens [root] to the rows currently visible. Closed branches are never
/// walked, so the cost follows what is open, not the size of the data.
///
/// The root itself has no row: its entries are the first level. A root
/// that is a single value, or an empty map or list, is one row without a
/// label.
List<JsonRow> flattenJson(
  Object? root, {
  required bool Function(String id, int depth) isOpen,
}) {
  final rows = <JsonRow>[];
  late final void Function(Object?, String, List<Object>, int) content;

  void node(
      Object? value, String label, String id, List<Object> path, int depth) {
    final count = _count(value);
    if (count == null) {
      rows.add(JsonRow(
        id: id,
        kind: JsonRowKind.leaf,
        depth: depth,
        label: label,
        path: path,
        value: value,
      ));
      return;
    }
    final open = count > 0 && isOpen(id, depth);
    rows.add(JsonRow(
      id: id,
      kind: value is List ? JsonRowKind.list : JsonRowKind.map,
      depth: depth,
      label: label,
      path: path,
      value: value,
      childCount: count,
      open: open,
    ));
    if (open) content(value, id, path, depth + 1);
  }

  void range(Object? container, String id, List<Object> path, int depth,
      int start, int end) {
    _forEachChild(container, start, end, (_, key, child) {
      node(child, '$key', jsonChildId(id, key), [...path, key], depth);
    });
  }

  content = (container, id, path, depth) {
    final count = _count(container)!;
    if (count <= jsonChunkSize) {
      range(container, id, path, depth, 0, count);
      return;
    }
    // A map has no index: list its entries once, not once per open range.
    if (container is Map) container = container.entries.toList();
    for (var start = 0; start < count; start += jsonChunkSize) {
      final end = math.min(start + jsonChunkSize, count);
      final chunkId = jsonChunkId(id, start);
      final open = isOpen(chunkId, depth);
      rows.add(JsonRow(
        id: chunkId,
        kind: JsonRowKind.chunk,
        depth: depth,
        label: '[$start … ${end - 1}]',
        path: path,
        childCount: end - start,
        open: open,
      ));
      if (open) range(container, id, path, depth + 1, start, end);
    }
  };

  final rootCount = _count(root);
  if (rootCount == null || rootCount == 0) {
    rows.add(JsonRow(
      id: '',
      kind: switch (root) {
        List() => JsonRowKind.list,
        Map() => JsonRowKind.map,
        _ => JsonRowKind.leaf,
      },
      depth: 0,
      label: null,
      path: const [],
      value: root,
    ));
  } else {
    content(root, '', const [], 0);
  }
  return rows;
}

/// A node that matches a search.
@immutable
class JsonMatch {
  /// Creates a match.
  const JsonMatch(this.id, this.path, this.ancestors);

  /// The node's row id.
  final String id;

  /// Map keys and list indexes from the root.
  final List<Object> path;

  /// Ids of the branches and chunks to open for the node to show.
  final List<String> ancestors;
}

/// The nodes whose map key or value contains [query] (case ignored), in
/// display order, and the ids of every branch and chunk to open so they
/// show. List indexes are not matched: searching `1` would hit every
/// tenth item.
({List<JsonMatch> matches, Set<String> open}) searchJson(
  Object? root,
  String query,
) {
  final needle = query.trim().toLowerCase();
  final matches = <JsonMatch>[];
  final open = <String>{};
  if (needle.isEmpty) return (matches: matches, open: open);
  final ancestors = <String>[];
  final path = <Object>[];

  void visit(Object? value, Object? key, String id) {
    final count = _count(value);
    final hit = (key is String && key.toLowerCase().contains(needle)) ||
        (count == null && '$value'.toLowerCase().contains(needle));
    if (hit) {
      matches.add(JsonMatch(id, List.unmodifiable(path), List.of(ancestors)));
      open.addAll(ancestors);
    }
    if (count == null || count == 0) return;
    if (id.isNotEmpty) ancestors.add(id);
    final chunked = count > jsonChunkSize;
    _forEachChild(value, 0, count, (index, childKey, child) {
      if (chunked) {
        ancestors.add(jsonChunkId(id, index - index % jsonChunkSize));
      }
      path.add(childKey);
      visit(child, childKey, jsonChildId(id, childKey));
      path.removeLast();
      if (chunked) ancestors.removeLast();
    });
    if (id.isNotEmpty) ancestors.removeLast();
  }

  visit(root, null, '');
  return (matches: matches, open: open);
}

/// The value at [path] in [root], and whether it exists.
({bool found, Object? value}) jsonValueAt(Object? root, List<Object> path) {
  Object? current = root;
  for (final segment in path) {
    switch (current) {
      case final Map<Object?, Object?> map
          when segment is String && map.containsKey(segment):
        current = map[segment];
      case final List<Object?> list
          when segment is int && segment >= 0 && segment < list.length:
        current = list[segment];
      default:
        return (found: false, value: null);
    }
  }
  return (found: true, value: current);
}

/// [path] as Dart index expressions, ready to paste after a variable:
/// `['items'][2]['title']`.
String formatJsonPath(List<Object> path) =>
    path.map((s) => s is int ? '[$s]' : "['${_escape('$s')}']").join();

String _escape(String s) => s
    .replaceAll(r'\', r'\\')
    .replaceAll("'", r"\'")
    .replaceAll(r'$', r'\$')
    .replaceAll('\n', r'\n')
    .replaceAll('\r', r'\r')
    .replaceAll('\t', r'\t');

/// The text a copy puts on the clipboard: a string as is, anything else as
/// indented JSON. Values JSON cannot encode, such as `NaN`, are written
/// with `toString()` instead of throwing.
String jsonCopyText(Object? value) => value is String
    ? value
    : JsonEncoder.withIndent('  ', (v) => v.toString()).convert(value);

/// [jsonCopyText] cut after [maxChars] and ended with `…`.
///
/// Encoding stops at the limit, so previewing a large branch costs about
/// [maxChars] of work, not the size of the branch: the bar rebuilds on every
/// selection and data change.
String jsonPreviewText(Object? value, {int maxChars = 2000}) {
  if (value is String) return value;
  final sink = _CappedSink(maxChars);
  try {
    JsonEncoder.withIndent('  ', (v) => v.toString())
        .startChunkedConversion(StringConversionSink.fromStringSink(sink))
      ..add(value)
      ..close();
  } on _CapReached {
    return '${sink.text}…';
  }
  return sink.text;
}

class _CapReached implements Exception {}

/// A string sink that throws once it holds more than [max] characters, which
/// aborts the encoder mid-way.
class _CappedSink implements StringSink {
  _CappedSink(this.max);

  final int max;
  final _buffer = StringBuffer();

  String get text {
    final s = _buffer.toString();
    return s.length > max ? s.substring(0, max) : s;
  }

  void _check() {
    if (_buffer.length > max) throw _CapReached();
  }

  @override
  void write(Object? object) {
    _buffer.write(object);
    _check();
  }

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) {
    _buffer.writeAll(objects, separator);
    _check();
  }

  @override
  void writeCharCode(int charCode) {
    _buffer.writeCharCode(charCode);
    _check();
  }

  @override
  void writeln([Object? object = '']) {
    _buffer.writeln(object);
    _check();
  }
}

/// Id of the child [key] of the node [id]. Keys are length-prefixed, so a
/// key containing the separator cannot collide with a nested path.
String jsonChildId(String id, Object key) => '$id/${'$key'.length}:$key';

/// Id of the chunk starting at [start] in the node [id]. A `#` never starts
/// a child id, which begins with a length.
String jsonChunkId(String id, int start) => '$id/#$start';

int? _count(Object? value) => switch (value) {
      final List<Object?> list => list.length,
      final Map<Object?, Object?> map => map.length,
      _ => null,
    };

void _forEachChild(
  Object? container,
  int start,
  int end,
  void Function(int index, Object key, Object? child) f,
) {
  switch (container) {
    case final List<MapEntry<Object?, Object?>> entries:
      for (var i = start; i < end; i++) {
        f(i, '${entries[i].key}', entries[i].value);
      }
    case final List<Object?> list:
      for (var i = start; i < end; i++) {
        f(i, i, list[i]);
      }
    case final Map<Object?, Object?> map:
      var i = 0;
      for (final e in map.entries) {
        if (i >= end) break;
        if (i >= start) f(i, '${e.key}', e.value);
        i++;
      }
  }
}

/// Reads the text typed over the leaf [previous].
///
/// A string stays a string, whatever it looks like: typing `42` in a string
/// field keeps `"42"`. Any other leaf takes a JSON literal (number, `true`,
/// `false`, `null`, or a quoted string). Throws a [FormatException] for
/// anything else.
Object? parseLeaf(String text, Object? previous) {
  if (previous is String) return text;
  final decoded = jsonDecode(text.trim());
  if (decoded is Map || decoded is List) {
    throw const FormatException('Enter a single value, not a map or a list.');
  }
  return decoded;
}
