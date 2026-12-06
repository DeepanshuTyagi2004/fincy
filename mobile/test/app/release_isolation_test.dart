import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `lib/dev/` holds fake numbers, so release builds must never reach it. Only
/// this file may import it, and only to use it inside `if (kDebugMode)`.
const _callSite = 'lib/features/home/home_page.dart';

/// An `import`, `export` or `part` directive that points into `lib/dev/`,
/// by package or relative path.
final _devImport = RegExp(
  r'''(?:import|export|part)\s+['"](?:package:fincy/dev/|(?:\.\./|\./)*dev/)''',
);

List<File> _dartFiles() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

String _rel(File f) => f.path.replaceAll(r'\', '/');

void main() {
  test('the directive pattern catches import, export and part', () {
    for (final directive in ['import', 'export', 'part']) {
      for (final target in [
        'package:fincy/dev/x.dart',
        'dev/x.dart',
        '../dev/x.dart',
        '../../dev/x.dart',
      ]) {
        expect(_devImport.hasMatch("$directive '$target';"), isTrue);
      }
    }
    expect(
      _devImport.hasMatch("import 'package:fincy/app/dev_x.dart';"),
      isFalse,
    );
  });

  test('only the Home call site imports lib/dev', () {
    final importers = [
      for (final f in _dartFiles())
        if (!_rel(f).startsWith('lib/dev/') &&
            _devImport.hasMatch(f.readAsStringSync()))
          _rel(f),
    ];
    expect(importers, [_callSite]);
  });

  test('the call site uses the debug menu only inside if (kDebugMode)', () {
    final source = File(_callSite).readAsStringSync();
    final uses = RegExp(r'\b(?:showDebugMenu|DebugMenu)\b').allMatches(source);
    expect(uses, isNotEmpty);
    final guards = RegExp(r'if \(kDebugMode\) \{').allMatches(source).toList();
    expect(guards, isNotEmpty);
    final blocks = [for (final g in guards) (g.end, _blockEnd(source, g.end))];
    for (final use in uses) {
      // The import line is the one allowed use outside a guard.
      final line = source.substring(
        source.lastIndexOf('\n', use.start) + 1,
        use.start,
      );
      if (line.contains('import ')) continue;
      expect(
        blocks.any((b) => use.start >= b.$1 && use.start < b.$2),
        isTrue,
        reason: 'unguarded debug menu use at offset ${use.start}',
      );
    }
  });
}

/// Offset of the brace closing the block whose opening brace ends at [from].
int _blockEnd(String s, int from) {
  var depth = 1;
  for (var i = from; i < s.length; i++) {
    if (s[i] == '{') depth++;
    if (s[i] == '}' && --depth == 0) return i;
  }
  return s.length;
}
