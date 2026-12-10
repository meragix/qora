import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_tree.dart';
import 'package:qora_devtools_overlay/src/model/data_edit.dart';

class _Todo {
  const _Todo();
}

void main() {
  group('jsonEditLimit', () {
    test('tells a typed model from large or deep JSON', () {
      expect(jsonEditLimit({'a': 1}), isNull);
      expect(jsonEditLimit(const _Todo()), JsonEditLimit.typed);
      final large = [
        for (var i = 0; i < 5000; i++) {'a': 1, 'b': 2, 'c': 3, 'd': 4},
      ];
      expect(jsonEditLimit(large), JsonEditLimit.tooLarge);
      Object? deep = 1;
      for (var i = 0; i < 70; i++) {
        deep = {'k': deep};
      }
      expect(jsonEditLimit(deep), JsonEditLimit.tooDeep);
    });
  });

  group('isJsonNative', () {
    test('refuses data deeper than the viewer shows', () {
      Object? deep = 1;
      for (var i = 0; i < 70; i++) {
        deep = {'k': deep};
      }
      expect(isJsonNative(deep), isFalse);
    });

    test('accepts nested JSON data', () {
      expect(
        isJsonNative({
          'a': [1, 2.5, 'x', true, null],
          'b': {'c': <String, dynamic>{}},
        }),
        isTrue,
      );
      expect(isJsonNative(null), isTrue);
    });

    test('rejects models, non-string keys and huge values', () {
      expect(isJsonNative(const _Todo()), isFalse);
      expect(isJsonNative([const _Todo()]), isFalse);
      expect(isJsonNative({1: 'a'}), isFalse);
      expect(isJsonNative(List.filled(10, 1), budget: 5), isFalse);
    });
  });

  group('parseLeaf', () {
    test('a string leaf stays a string', () {
      expect(parseLeaf('42', 'old'), '42');
      expect(parseLeaf(' spaced ', 'old'), ' spaced ');
    });

    test('other leaves take a JSON literal', () {
      expect(parseLeaf('42', 1), 42);
      expect(parseLeaf('false', true), false);
      expect(parseLeaf('null', 3), isNull);
      expect(parseLeaf('"now text"', 3), 'now text');
    });

    test('rejects invalid JSON and containers', () {
      expect(() => parseLeaf('abc', 1), throwsFormatException);
      expect(() => parseLeaf('[1]', 1), throwsFormatException);
    });
  });

  group('replaceAt', () {
    test('replaces a nested value and leaves the original alone', () {
      // Data as an API client decodes it: Map<String, dynamic> and
      // List<dynamic> all the way down.
      final root = jsonDecode('{"items": [{"done": false}]}') as Map;
      final next = replaceAt(root, ['items', 0, 'done'], true);

      expect(next, {
        'items': [
          {'done': true},
        ],
      });
      expect(root['items'][0]['done'], isFalse);
    });

    test('a typed list keeps its element type', () {
      final next = replaceAt(
        <Map<String, dynamic>>[
          {'a': 1},
        ],
        [0, 'a'],
        2,
      );
      expect(next, isA<List<Map<String, dynamic>>>());
      expect(() => replaceAt(<int>[1], [0], 'x'), throwsA(isA<TypeError>()));
    });

    test('an empty path replaces the root', () {
      expect(replaceAt(1, const [], 2), 2);
    });

    test('a missing path throws', () {
      expect(() => replaceAt({'a': 1}, ['b'], 2), throwsArgumentError);
      expect(() => replaceAt([1], [3], 2), throwsArgumentError);
      expect(() => replaceAt({'a': 1}, [0], 2), throwsArgumentError);
    });
  });
}
