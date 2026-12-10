import 'dart:convert';

/// Whether [value] is JSON data the overlay may edit: `null`, a bool, a
/// number, a string, or maps with string keys and lists of those, nested.
///
/// Typed models are not: an edit would replace the model with a map. The
/// walk stops after [budget] nodes and answers false, so a huge value is
/// not walked twice per frame.
bool isJsonNative(Object? value, {int budget = 20000}) {
  var left = budget;
  bool visit(Object? v) {
    if (--left < 0) return false;
    return switch (v) {
      null || bool() || num() || String() => true,
      final List<Object?> list => list.every(visit),
      final Map<Object?, Object?> map =>
        map.entries.every((e) => e.key is String && visit(e.value)),
      _ => false,
    };
  }

  return visit(value);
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

/// A copy of [root] with the value at [path] replaced by [value].
///
/// [path] holds map keys (strings) and list indexes (ints) from the root.
/// Only the containers on the path are copied: maps as
/// `Map<String, dynamic>`, lists with their own element type. [root] is left
/// untouched, since the app may hold it. Throws an [ArgumentError] when the
/// path does not exist, and a [TypeError] when [value] does not fit a typed
/// list.
Object? replaceAt(Object? root, List<Object> path, Object? value) {
  if (path.isEmpty) return value;
  final [head, ...rest] = path;
  switch (root) {
    case final Map<Object?, Object?> map when head is String:
      if (!map.containsKey(head)) {
        throw ArgumentError.value(path, 'path', 'No key "$head"');
      }
      return <String, dynamic>{
        for (final e in map.entries) e.key as String: e.value,
      }..[head] = replaceAt(map[head], rest, value);
    case final List<Object?> list when head is int:
      if (head < 0 || head >= list.length) {
        throw ArgumentError.value(path, 'path', 'No index $head');
      }
      // toList keeps the runtime element type, so a List<Map<String,
      // dynamic>> stays one and still matches the query type.
      return list.toList()..[head] = replaceAt(list[head], rest, value);
    default:
      throw ArgumentError.value(path, 'path', 'Cannot go into $root');
  }
}
