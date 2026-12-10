/// Why the overlay cannot edit a value.
enum JsonEditLimit {
  /// A model or another non-JSON object: an edit would replace it with a
  /// map.
  typed,

  /// More nodes than the explorer converts: past that it shows a `…`
  /// marker, and an edit there would overwrite data it does not show.
  tooLarge,

  /// Nested deeper than the explorer shows, for the same reason.
  tooDeep,
}

/// Why [value] cannot be edited, or `null` when it is JSON data the
/// overlay may edit.
JsonEditLimit? jsonEditLimit(
  Object? value, {
  int budget = 20000,
  int maxDepth = 64,
}) {
  var left = budget;
  JsonEditLimit? limit;
  bool visit(Object? v, int depth) {
    if (--left < 0) {
      limit ??= JsonEditLimit.tooLarge;
      return false;
    }
    if (depth > maxDepth) {
      limit ??= JsonEditLimit.tooDeep;
      return false;
    }
    final ok = switch (v) {
      null || bool() || num() || String() => true,
      final List<Object?> list => list.every((e) => visit(e, depth + 1)),
      final Map<Object?, Object?> map =>
        map.entries.every((e) => e.key is String && visit(e.value, depth + 1)),
      _ => false,
    };
    if (!ok) limit ??= JsonEditLimit.typed;
    return ok;
  }

  visit(value, 0);
  return limit;
}

/// Whether [value] is JSON data the overlay may edit: `null`, a bool, a
/// number, a string, or maps with string keys and lists of those, nested.
///
/// Typed models are not: an edit would replace the model with a map. The
/// walk stops after [budget] nodes or below [maxDepth] levels and answers
/// false, matching what the explorer shows: past those limits it shows a
/// `…` marker, and editing that would overwrite the hidden data.
bool isJsonNative(Object? value, {int budget = 20000, int maxDepth = 64}) =>
    jsonEditLimit(value, budget: budget, maxDepth: maxDepth) == null;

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
