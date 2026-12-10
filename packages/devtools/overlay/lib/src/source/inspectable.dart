import 'package:qora/qora.dart';

/// Converts a live cache value into a JSON-like tree (maps, lists, strings,
/// numbers, booleans, null) for the data viewers.
///
/// Called only for what the panel shows, never on the fetch path. An object
/// is converted with [toJson] when given (the query's `QoraOptions.toJson`),
/// then with its own `toJson()` method, then shown as `toString()`. A
/// throwing conversion falls back to the next one, so a broken model never
/// breaks the panel. An [InfiniteData] shows its pages and page params.
///
/// A value that contains itself shows `<cycle>` where it repeats. After a
/// fixed number of nodes, a list or map ends with a single `…`, so wide
/// data and shared references cannot make the conversion explode.
Object? toInspectable(Object? value, {Object? Function(Object?)? toJson}) =>
    _Converter(toJson).convert(value, 0);

class _Converter {
  _Converter(this._rootToJson);

  static const _maxDepth = 64;
  static const _maxNodes = 20000;

  final Object? Function(Object?)? _rootToJson;
  final Set<Object> _visiting = Set.identity();
  int _nodes = 0;

  bool get _exhausted => _nodes >= _maxNodes;

  Object? convert(Object? value, int depth) {
    _nodes++;
    if (depth > _maxDepth || _nodes > _maxNodes) return '…';
    if (value == null || value is bool || value is num || value is String) {
      return value;
    }
    if (!_visiting.add(value)) return '<cycle>';
    try {
      return _convertObject(value, depth);
    } finally {
      _visiting.remove(value);
    }
  }

  Object? _convertObject(Object value, int depth) {
    // The query's own serializer wins for any root value, collections
    // included: a List<Post> option must not be bypassed by the list walk.
    final rootToJson = _rootToJson;
    if (rootToJson != null && depth == 0) {
      try {
        final json = rootToJson(value);
        if (!identical(json, value)) return convert(json, depth + 1);
      } catch (_) {
        // Fall through to the generic conversion.
      }
    }
    if (value is Map) {
      final out = <String, Object?>{};
      for (final e in value.entries) {
        if (_exhausted) {
          out['…'] = '…';
          break;
        }
        out[e.key.toString()] = convert(e.value, depth + 1);
      }
      return out;
    }
    if (value is Iterable) {
      final out = <Object?>[];
      for (final item in value) {
        if (_exhausted) {
          out.add('…');
          break;
        }
        out.add(convert(item, depth + 1));
      }
      return out;
    }
    if (value is InfiniteData) {
      return {
        'pages': convert(value.pages, depth + 1),
        'pageParams': convert(value.pageParams, depth + 1),
      };
    }
    if (value is DateTime) return value.toIso8601String();
    if (value is Enum) return value.name;
    try {
      // ignore: avoid_dynamic_calls
      final json = (value as dynamic).toJson();
      return convert(json as Object?, depth + 1);
    } catch (_) {
      return value.toString();
    }
  }
}
