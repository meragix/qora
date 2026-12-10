import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The dependency rules of the overlay sources, checked on their imports.
///
/// - Only `source/` and the public entry widget import `qora`: the UI works
///   on overlay models, so it can later run on another source (the DevTools
///   extension) without change.
/// - Nothing imports `qora_devtools_shared`: its DTOs are the VM Service
///   protocol, not the overlay's models.
/// - `model/` and `design/` import only themselves; `source/` imports only
///   itself and `model/`.
/// - A feature imports its own folder, never the shell, and another feature
///   only through the entries listed in [_sharedFeatureFiles].
void main() {
  const pkg = 'package:qora_devtools_overlay/src/';
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  Map<String, List<String>> importsBy(bool Function(String path) where) => {
        for (final f in files)
          if (where(_rel(f)))
            _rel(f): RegExp(r"^import '([^']+)';", multiLine: true)
                .allMatches(f.readAsStringSync())
                .map((m) => m.group(1)!)
                .toList(),
      };

  List<String> violations(
    Map<String, List<String>> imports,
    bool Function(String file, String import) allowed,
  ) =>
      [
        for (final MapEntry(key: file, value: list) in imports.entries)
          for (final i in list)
            if (!allowed(file, i)) '$file imports $i',
      ];

  test('finds the sources', () {
    expect(files.length, greaterThan(40));
  });

  test('only source/ and the entry widget import qora', () {
    final bad = violations(
      importsBy((_) => true),
      (file, i) =>
          !i.startsWith('package:qora/') ||
          file.startsWith('src/source/') ||
          file == 'src/qora_devtools_overlay_widget.dart',
    );
    expect(bad, isEmpty);
  });

  test('nothing imports qora_devtools_shared', () {
    final bad = violations(
      importsBy((_) => true),
      (_, i) => !i.startsWith('package:qora_devtools_shared/'),
    );
    expect(bad, isEmpty);
  });

  test('model/, design/ and source/ stay below the UI', () {
    bool only(String i, List<String> layers) =>
        !i.startsWith(pkg) || layers.any((l) => i.startsWith('$pkg$l/'));
    final bad = [
      ...violations(
        importsBy((f) => f.startsWith('src/model/')),
        (_, i) => only(i, ['model']),
      ),
      ...violations(
        importsBy((f) => f.startsWith('src/design/')),
        (_, i) => only(i, ['design']),
      ),
      ...violations(
        importsBy((f) => f.startsWith('src/source/')),
        (_, i) => only(i, ['source', 'model']),
      ),
    ];
    expect(bad, isEmpty);
  });

  test('features import their own folder and shared entries only', () {
    final bad = violations(
      importsBy((f) => f.startsWith('src/features/')),
      (file, i) {
        if (!i.startsWith('${pkg}features/')) {
          return !i.startsWith('${pkg}shell/');
        }
        final own = file.split('/')[2];
        final target = i.substring(pkg.length);
        return target.startsWith('features/$own/') ||
            _sharedFeatureFiles.contains(target);
      },
    );
    expect(bad, isEmpty);
  });
}

/// Feature files other features may import, each with its reason.
const _sharedFeatureFiles = {
  // The panel preferences: the queries list reads its sort and filters.
  'features/settings/devtools_settings.dart',
  // The History tab of the query details.
  'features/timeline/query_history.dart',
};

String _rel(File f) =>
    f.path.replaceAll(r'\', '/').replaceFirst(RegExp('^lib/'), '');
