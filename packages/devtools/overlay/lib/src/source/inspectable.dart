/// Converts a live cache value into a JSON-like tree (maps, lists, strings,
/// numbers, booleans, null) for the data viewers.
///
/// Called only for what the panel shows, never on the fetch path. An object
/// is converted with [toJson] when given (the query's `QoraOptions.toJson`),
/// then with its own `toJson()` method, then shown as `toString()`. A
/// throwing conversion falls back to the next one, so a broken model never
/// breaks the panel.
Object? toInspectable(Object? value, {Object? Function(Object?)? toJson}) =>
    _convert(value, toJson, 0);

const _maxDepth = 64;

Object? _convert(Object? value, Object? Function(Object?)? toJson, int depth) {
  if (depth > _maxDepth) return '…';
  if (value == null || value is bool || value is num || value is String) {
    return value;
  }
  // The query's own serializer wins for any root value, collections
  // included: a List<Post> option must not be bypassed by the list walk.
  if (toJson != null && depth == 0) {
    try {
      return _convert(toJson(value), null, depth + 1);
    } catch (_) {
      // Fall through to the generic conversion.
    }
  }
  if (value is Map) {
    return {
      for (final e in value.entries)
        e.key.toString(): _convert(e.value, toJson, depth + 1),
    };
  }
  if (value is Iterable) {
    return [for (final item in value) _convert(item, toJson, depth + 1)];
  }
  if (value is DateTime) return value.toIso8601String();
  if (value is Enum) return value.name;
  try {
    // ignore: avoid_dynamic_calls
    final json = (value as dynamic).toJson();
    return _convert(json as Object?, null, depth + 1);
  } catch (_) {
    return value.toString();
  }
}
