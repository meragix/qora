import 'package:flutter_test/flutter_test.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/explorer_controller.dart';
import 'package:qora_devtools_overlay/src/design/json_explorer/json_tree.dart';

void main() {
  group('flattenJson', () {
    test(
        'the root entries are the first level; closed branches are not '
        'walked', () {
      final asked = <String>[];
      final rows = flattenJson(
        {
          'user': {'name': 'Ada'},
          'n': 1,
        },
        isOpen: (id, _) {
          asked.add(id);
          return false;
        },
      );

      expect(rows.map((r) => r.label), ['user', 'n']);
      expect(rows.first.kind, JsonRowKind.map);
      expect(rows.first.childCount, 1);
      expect(rows.last.path, ['n']);
      expect(asked, hasLength(1));
    });

    test('a single value or an empty root is one row without label', () {
      expect(flattenJson(42, isOpen: (_, __) => true).single.label, isNull);
      expect(
        flattenJson(<String, Object?>{}, isOpen: (_, __) => true).single.kind,
        JsonRowKind.map,
      );
    });

    test('a large list opens in ranges of 100', () {
      final data = [for (var i = 0; i < 250; i++) i];
      final closed = flattenJson(data, isOpen: (_, __) => false);
      expect(closed.map((r) => r.label),
          ['[0 … 99]', '[100 … 199]', '[200 … 249]']);
      expect(closed.every((r) => r.kind == JsonRowKind.chunk), isTrue);

      final second = closed[1].id;
      final open = flattenJson(data, isOpen: (id, _) => id == second);
      final items = open.where((r) => r.kind == JsonRowKind.leaf).toList();
      expect(items, hasLength(100));
      expect(items.first.path, [100]);
      expect(items.first.depth, 1);
    });

    test('a key with a slash does not share an id with a nested path', () {
      final rows = flattenJson(
        {
          'a/b': 1,
          'a': {'b': 2},
        },
        isOpen: (_, __) => true,
      );
      final ids = rows.map((r) => r.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });
  });

  group('searchJson', () {
    test('matches keys and values, case ignored, and opens their branches', () {
      final data = {
        'user': {'name': 'Ada', 'role': 'admin'},
        'Admins': 2,
      };
      final result = searchJson(data, 'ADMIN');
      expect(result.matches, hasLength(2));

      final rows =
          flattenJson(data, isOpen: (id, _) => result.open.contains(id));
      expect(rows.map((r) => r.label), contains('role'));
    });

    test('list indexes are not matched as keys', () {
      final data = [for (var i = 0; i < 20; i++) 'x'];
      expect(searchJson(data, '1').matches, isEmpty);
    });

    test('opens the range holding a match in a map of more than 100 keys', () {
      final data = {for (var i = 0; i < 250; i++) 'k$i': i};
      final result = searchJson(data, 'k150');
      final match = result.matches.single;
      expect(match.path, ['k150']);
      final rows =
          flattenJson(data, isOpen: (id, _) => result.open.contains(id));
      expect(rows.where((r) => r.id == match.id), hasLength(1));
    });

    test('opens the range holding a match in a large list', () {
      final data = [for (var i = 0; i < 250; i++) 'item $i'];
      final result = searchJson(data, 'item 150');
      final rows =
          flattenJson(data, isOpen: (id, _) => result.open.contains(id));
      expect(
        rows.where((r) => r.id == result.matches.single.id),
        hasLength(1),
      );
    });
  });

  test('jsonValueAt follows keys and indexes', () {
    final data = {
      'items': [
        {'title': 'a'},
      ],
    };
    expect(jsonValueAt(data, ['items', 0, 'title']).value, 'a');
    expect(jsonValueAt(data, ['items', 3]).found, isFalse);
    expect(jsonValueAt(data, ['items', 'x']).found, isFalse);
  });

  test('a path pastes as Dart index expressions', () {
    expect(formatJsonPath(['items', 2, 'title']), "['items'][2]['title']");
    expect(formatJsonPath([r"it's $x"]), r"['it\'s \$x']");
    expect(formatJsonPath(['a\nb']), r"['a\nb']");
  });

  test('copy writes a string as is and survives NaN', () {
    expect(jsonCopyText('a "b"'), 'a "b"');
    expect(jsonCopyText({'x': double.nan}), contains('NaN'));
  });

  group('JsonExplorerController', () {
    test('an edit survives new data that leaves its value alone', () {
      final c = JsonExplorerController()..attach({'a': 1, 'b': 1});
      c.select(_leaf(c, 'a'));
      c.startEditing('1');
      c.draft = '5';

      c.attach({'a': 1, 'b': 2});
      expect(c.editing, isTrue);
      expect(c.draft, '5');
      expect(c.notice, isNull);
    });

    test('an edit closes with a notice when its value changes', () {
      final c = JsonExplorerController()..attach({'a': 1});
      c.select(_leaf(c, 'a'));
      c.startEditing('1');

      c.attach({'a': 2});
      expect(c.editing, isFalse);
      expect(c.notice, contains('changed'));
      expect(c.selectedPath, ['a']);
    });

    test('the selection clears when its value disappears', () {
      final c = JsonExplorerController()..attach({'a': 1});
      c.select(_leaf(c, 'a'));

      c.attach({'b': 1});
      expect(c.selectedPath, isNull);
    });

    test('search selects the first match and wraps around', () {
      final c = JsonExplorerController()
        ..attach({
          'x': {'name': 'Ada'},
          'y': {'name': 'Bob'},
        });
      c.search('name');
      expect(c.matches, hasLength(2));
      expect(c.selectedPath, ['x', 'name']);

      c.nextMatch();
      c.nextMatch();
      expect(c.selectedPath, ['x', 'name']);
    });

    test('a match stays reachable after collapse all', () {
      final c = JsonExplorerController()
        ..attach({
          'user': {'name': 'Ada'},
          'team': {'lead': 'Ada'},
        });
      c.search('ada');
      c.collapseAll();

      c.nextMatch();
      expect(c.selectedPath, ['team', 'lead']);
      final rows = flattenJson(c.root, isOpen: c.isOpen);
      expect(rows.map((r) => r.id), contains(c.selectedId));
    });

    test('a branch closed during a search stays closed on new data', () {
      final c = JsonExplorerController()
        ..attach({
          'user': {'name': 'Ada'},
        });
      c.search('ada');
      final user = flattenJson(c.root, isOpen: c.isOpen).first;
      c.toggle(user);

      c.attach({
        'user': {'name': 'Ada Lovelace'},
      });
      expect(c.isOpen(user.id, 0), isFalse);
    });

    test('a chunk can be selected, without a detail path', () {
      final c = JsonExplorerController()
        ..attach([for (var i = 0; i < 250; i++) i]);
      c.select(flattenJson(c.root, isOpen: c.isOpen).first);
      expect(c.selectedId, isNotNull);
      expect(c.selectedPath, isNull);
    });

    test('closing the bar clears a notice', () {
      final c = JsonExplorerController()..attach({'a': 1});
      c.select(_leaf(c, 'a'));
      c.startEditing('1');
      c.attach({'b': 1});
      expect(c.notice, isNotNull);

      c.clearSelection();
      expect(c.notice, isNull);
    });

    test('a detach from an older explorer keeps a newer attach', () {
      final c = JsonExplorerController();
      final root = {'a': 1};
      c.attach(root, owner: 'old');
      c.attach(root, owner: 'new');

      c.detach('old');
      expect(c.root, same(root));
      c.detach('new');
      expect(c.root, isNull);
    });

    test('new data with fewer matches keeps what the user closed and picked',
        () {
      final c = JsonExplorerController()
        ..attach({
          'user': {'name': 'Ada'},
          'team': {'lead': 'Ada'},
        });
      c.search('ada');
      c.nextMatch(); // index 1: team.lead
      final user = flattenJson(c.root, isOpen: c.isOpen).first;
      c.toggle(user);
      final team = flattenJson(c.root, isOpen: c.isOpen)
          .firstWhere((r) => r.label == 'team');
      c.select(team);

      c.attach({
        'user': {'name': 'Ada'},
        'team': {'lead': 'Bob'},
      });
      expect(c.isOpen(user.id, 0), isFalse);
      expect(c.selectedPath, ['team']);
    });

    test('a selected range clears when the list shrinks below it', () {
      final c = JsonExplorerController()
        ..attach([for (var i = 0; i < 250; i++) i]);
      c.select(flattenJson(c.root, isOpen: c.isOpen).last); // [200 … 249]

      c.attach([for (var i = 0; i < 50; i++) i]);
      expect(c.selectedId, isNull);
    });

    test('the counter does not claim a match the selection is not on', () {
      final c = JsonExplorerController()
        ..attach({'a': 'x', 'b': 'x', 'c': 'y'});
      c.search('x');
      c.nextMatch(); // b
      c.select(_leaf(c, 'c'));

      c.attach({'a': 'x', 'b': 'z', 'c': 'y'});
      expect(c.matchIndex, -1);
      c.nextMatch();
      expect(c.selectedPath, ['a']);
    });

    test('stepping matches while editing does nothing', () {
      final c = JsonExplorerController()..attach({'a': 'x', 'b': 'x'});
      c.search('x');
      c.startEditing('x');
      c.nextMatch();
      expect(c.matchIndex, 0);
    });

    test('collapse all closes branches open by default', () {
      final c = JsonExplorerController(autoExpandDepth: 5)
        ..attach({
          'a': {
            'b': {'c': 1},
          },
        });
      expect(flattenJson(c.root, isOpen: c.isOpen), hasLength(3));

      c.collapseAll();
      expect(flattenJson(c.root, isOpen: c.isOpen), hasLength(1));
    });
  });

  group('jsonPreviewText', () {
    test('matches the copied text when short', () {
      const value = {
        'id': '1',
        'tags': [1, 2],
      };
      expect(jsonPreviewText(value), jsonCopyText(value));
    });

    test('stops at the limit and ends with an ellipsis', () {
      final value = [for (var i = 0; i < 100000; i++) 'item $i'];
      final preview = jsonPreviewText(value, maxChars: 50);

      expect(preview, hasLength(51));
      expect(preview, endsWith('…'));
      expect(jsonCopyText(value), startsWith(preview.substring(0, 50)));
    });
  });
}

JsonRow _leaf(JsonExplorerController c, String label) =>
    flattenJson(c.root, isOpen: c.isOpen).firstWhere((r) => r.label == label);
