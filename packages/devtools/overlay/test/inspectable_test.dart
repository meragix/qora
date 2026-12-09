import 'package:flutter_test/flutter_test.dart';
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
}
