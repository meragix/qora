import 'package:flutter_test/flutter_test.dart';
import 'package:qora/qora.dart';
import 'package:qora_devtools_overlay/src/source/inspectable.dart';

class _Todo {
  const _Todo(this.title);
  final String title;
  Map<String, Object?> toJson() => {'title': title};
}

class _Broken {
  Map<String, Object?> toJson() => throw StateError('broken');
  @override
  String toString() => 'Broken()';
}

class _Plain {
  _Plain(this.title);
  final String title;
}

class _Page {
  const _Page(this.todos, {required this.hasMore});
  final List<_Todo> todos;
  final bool hasMore;
  Map<String, Object?> toJson() => {'todos': todos, 'hasMore': hasMore};
}

enum _Kind { a }

void main() {
  test('keeps JSON values and converts nested models', () {
    expect(
      toInspectable({
        'n': 1,
        'todos': [const _Todo('a')],
        1: true,
      }),
      {
        'n': 1,
        'todos': [
          {'title': 'a'},
        ],
        '1': true,
      },
    );
  });

  test('prefers the query toJson for the root value', () {
    expect(
      toInspectable(const _Todo('a'), toJson: (v) => {'custom': true}),
      {'custom': true},
    );
  });

  test('applies the query toJson to a list or map root', () {
    final posts = [_Plain('a'), _Plain('b')];
    expect(
      toInspectable(
        posts,
        toJson: (v) => [for (final p in v! as List<_Plain>) p.title],
      ),
      ['a', 'b'],
    );
  });

  test('falls back when a conversion throws', () {
    expect(toInspectable(_Broken()), 'Broken()');
    expect(
      toInspectable(const _Todo('a'), toJson: (_) => throw StateError('x')),
      {'title': 'a'},
    );
  });

  test('shows dates, enums and plain objects readably', () {
    expect(toInspectable(DateTime.utc(2026)), '2026-01-01T00:00:00.000Z');
    expect(toInspectable(_Kind.a), 'a');
    expect(toInspectable(Object()), "Instance of 'Object'");
  });

  test('shows the pages of an infinite query', () {
    final data = InfiniteData<List<int>, int>(
      pages: const [
        [1, 2],
        [3],
      ],
      pageParams: const [0, 1],
    );

    expect(toInspectable(data), {
      'pages': [
        [1, 2],
        [3],
      ],
      'pageParams': [0, 1],
    });
  });

  test('expands infinite pages that are models with toJson', () {
    final data = InfiniteData<_Page, int>(
      pages: const [
        _Page([_Todo('a')], hasMore: true),
      ],
      pageParams: const [1],
    );

    expect(toInspectable(data), {
      'pages': [
        {
          'todos': [
            {'title': 'a'},
          ],
          'hasMore': true,
        },
      ],
      'pageParams': [1],
    });
    // Without toJson a page can only show as text: Dart has no reflection.
    expect(
      toInspectable(InfiniteData<_Plain, int>(
        pages: [_Plain('a')],
        pageParams: const [1],
      )),
      {
        'pages': ["Instance of '_Plain'"],
        'pageParams': [1],
      },
    );
  });

  test('stops at a cycle', () {
    final m = <String, Object?>{};
    m['a'] = m;
    m['b'] = m;

    expect(toInspectable(m), {'a': '<cycle>', 'b': '<cycle>'});
  });

  test('shared references deep down stay cheap', () {
    Object? node = 1;
    for (var i = 0; i < 40; i++) {
      node = [node, node];
    }
    final watch = Stopwatch()..start();
    toInspectable(node);

    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
  });

  test('a wide value is cut to the node budget', () {
    final out = toInspectable(List<int>.filled(30000, 1))! as List<Object?>;

    expect(out.length, lessThan(25000));
    expect(out.last, '…');
  });
}
