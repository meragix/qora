import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Widgets use theme tokens only, so both themes stay complete: a raw color
/// in a widget would look right in one theme and wrong in the other.
void main() {
  test('raw colors live in the theme file only', () {
    final offenders = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.endsWith('theme/devtools_theme.dart'));
    final raw = RegExp(r'Color\(0x|Colors\.(?!transparent\b)');
    for (final file in files) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (raw.hasMatch(lines[i])) offenders.add('${file.path}:${i + 1}');
      }
    }

    expect(offenders, isEmpty);
  });
}
