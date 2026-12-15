import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The dependency rules of the overlay sources, checked on their import,
/// export and part directives.
///
/// - Only `source/` and the public entry widget import `qora`: the UI never
///   names a core type, so moving to another source (the DevTools
///   extension) touches `source/` and the controller constructors only.
/// - Nothing imports `qora_devtools_shared`: its DTOs are the VM Service
///   protocol, not the overlay's models.
/// - `model/` and `design/` import only themselves; `source/` imports only
///   itself and `model/`.
/// - Widgets reach `source/` only for the helpers that hold no client
///   ([_widgetSafeSources]); feature controllers and notifiers own the
///   sources.
/// - A feature imports its own folder, never the shell, and another feature
///   only through [_sharedFeatureFiles].
void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
  final deps = {for (final f in files) _rel(f): _directives(f)};

  List<String> violations(
    bool Function(String file) where,
    bool Function(String file, String uri) allowed,
  ) =>
      [
        for (final MapEntry(key: file, value: uris) in deps.entries)
          if (where(file))
            for (final uri in uris)
              if (!allowed(file, uri)) '$file -> $uri',
      ];

  test('finds the sources and their directives', () {
    expect(files.length, greaterThan(40));
    expect(deps['src/source/query_source.dart'], contains('package:qora/'));
  });

  test('parses every directive form', () {
    const sample = '''
import 'package:qora/qora.dart' show QoraClient;
import "package:qora/qora.dart" as q;
export 'package:qora/qora.dart';
import 'a.dart'
    if (dart.library.io) 'package:qora/qora.dart';
import '../model/query_view.dart';
part 'x.g.dart';
''';
    final uris = _parse(sample, 'src/features/queue/queue_row.dart');
    expect(uris, [
      'package:qora/',
      'package:qora/',
      'package:qora/',
      'src/features/queue/a.dart',
      'package:qora/',
      'src/features/model/query_view.dart',
      'src/features/queue/x.g.dart',
    ]);
  });

  test('only source/ and the entry widget import qora', () {
    final bad = violations(
      (f) => !f.startsWith('src/source/') && f != _entry,
      (_, uri) => uri != 'package:qora/',
    );
    expect(bad, isEmpty);
  });

  test('no file re-exports qora, so importing a source never leaks it', () {
    final bad = [
      for (final f in files)
        for (final uri in _parse(
          f.readAsStringSync(),
          _rel(f),
          kinds: 'export',
        ))
          if (uri.startsWith('package:qora')) '${_rel(f)} exports $uri',
    ];
    expect(bad, isEmpty);
  });

  test('nothing imports qora_devtools_shared', () {
    final bad = violations(
      (_) => true,
      (_, uri) => uri != 'package:qora_devtools_shared/',
    );
    expect(bad, isEmpty);
  });

  test('model/, design/ and source/ stay below the UI', () {
    bool only(String uri, List<String> layers) =>
        !uri.startsWith('src/') || layers.any((l) => uri.startsWith('src/$l/'));
    final bad = [
      ...violations(
        (f) => f.startsWith('src/model/'),
        (_, uri) => only(uri, ['model']),
      ),
      ...violations(
        (f) => f.startsWith('src/design/'),
        (_, uri) => only(uri, ['design']),
      ),
      ...violations(
        (f) => f.startsWith('src/source/'),
        (_, uri) => only(uri, ['source', 'model']),
      ),
    ];
    expect(bad, isEmpty);
  });

  test('widgets reach source/ only for helpers without a client', () {
    bool isOwner(String f) =>
        f.startsWith('src/features/') &&
        (f.endsWith('_controller.dart') || f.endsWith('_notifier.dart'));
    final bad = violations(
      (f) =>
          (f.startsWith('src/features/') || f.startsWith('src/shell/')) &&
          !isOwner(f),
      (_, uri) =>
          !uri.startsWith('src/source/') || _widgetSafeSources.contains(uri),
    );
    expect(bad, isEmpty);
  });

  test('features import their own folder and shared entries only', () {
    final bad = violations(
      (f) => f.startsWith('src/features/'),
      (file, uri) {
        if (uri.startsWith('src/shell/')) return false;
        if (!uri.startsWith('src/features/')) return true;
        final own = file.split('/')[2];
        return uri.startsWith('src/features/$own/') ||
            _sharedFeatureFiles.contains(uri);
      },
    );
    expect(bad, isEmpty);
  });
}

const _entry = 'src/qora_devtools_overlay_widget.dart';

/// Feature files other features may import, each with its reason.
const _sharedFeatureFiles = {
  // The panel preferences: the queries list reads its sort and filters.
  'src/features/settings/devtools_settings.dart',
  // The History tab of the query details.
  'src/features/timeline/query_history.dart',
};

/// `source/` files that hold no client, which widgets may import.
const _widgetSafeSources = {
  'src/source/inspectable.dart',
  'src/source/panel_clock.dart',
};

String _rel(File f) =>
    f.path.replaceAll(r'\', '/').replaceFirst(RegExp('^lib/'), '');

List<String> _directives(File f) => _parse(f.readAsStringSync(), _rel(f));

/// The URIs of the import, export and part directives of [source], the
/// conditional ones included. Package URIs are cut to `package:<name>/`;
/// this package's and relative ones become paths under `lib/`, such as
/// `src/model/query_view.dart`.
List<String> _parse(
  String source,
  String file, {
  String kinds = 'import|export|part',
}) {
  final self = Uri.parse('package:qora_devtools_overlay/$file');
  final directive = RegExp(
    '^\\s*(?:$kinds)\\b(?!\\s+of\\b)[^;]*;',
    multiLine: true,
  );
  final quoted = RegExp(r'''['"]([^'"]+)['"]''');
  return [
    for (final d in directive.allMatches(source))
      for (final q in quoted.allMatches(d.group(0)!))
        _normalize(self.resolve(q.group(1)!)),
  ];
}

String _normalize(Uri uri) {
  if (uri.scheme != 'package') return uri.toString();
  final [name, ...path] = uri.pathSegments;
  return name == 'qora_devtools_overlay' ? path.join('/') : 'package:$name/';
}
