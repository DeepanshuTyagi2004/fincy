import 'dart:io';

/// Hand-written files left out of the gate, each with its reason.
const _excluded = {
  'lib/fincy_engine.dart': 'export list only, no executable lines',
  'lib/src/ingest/channel.dart': 'enum declaration only, no executable lines',
  'lib/src/classify/name_words.dart':
      'const word set only, no executable lines',
  'lib/src/store/tables.dart':
      'Drift table declarations, read by drift_dev at build time, never executed',
};

/// Fails (exit 1) unless every line of hand-written code under `lib/` is
/// covered in `coverage/lcov.info`.
void main() {
  final lcov = File('coverage/lcov.info');
  if (!lcov.existsSync()) {
    stderr.writeln(
      'coverage/lcov.info missing; run coverage:test_with_coverage',
    );
    exit(1);
  }

  final packageRoot = Directory.current.absolute.path;
  var covered = 0;
  var total = 0;
  var inScope = false;
  var file = '';
  final seen = <String>{};

  for (final line in lcov.readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      file = _relativeToPackage(line.substring(3), packageRoot);
      seen.add(file);
      inScope =
          file.startsWith('lib/') &&
          !file.endsWith('.g.dart') &&
          !_excluded.containsKey(file);
    } else if (inScope && line.startsWith('DA:')) {
      final parts = line.substring(3).split(',');
      total++;
      if (int.parse(parts[1]) == 0) {
        stdout.writeln('$file:${parts[0]}');
      } else {
        covered++;
      }
    }
  }

  // A file no test imports is absent from lcov, and would pass unnoticed.
  var missing = 0;
  for (final entity in Directory('lib').listSync(recursive: true)) {
    final path = entity.path.replaceAll('\\', '/');
    if (entity is! File || !path.endsWith('.dart')) continue;
    if (path.endsWith('.g.dart') || _excluded.containsKey(path)) continue;
    if (!seen.contains(path)) {
      stdout.writeln('not in lcov: $path');
      missing++;
    }
  }

  _excluded.forEach((file, why) => stdout.writeln('excluded $file: $why'));

  final percent = total == 0 ? 0.0 : covered * 100 / total;
  stdout.writeln('$covered/$total ${percent.toStringAsFixed(1)}%');
  if (total == 0 || covered != total || missing > 0) exit(1);
}

String _relativeToPackage(String path, String packageRoot) {
  final normalized = path.replaceAll('\\', '/');
  final root = '${packageRoot.replaceAll('\\', '/')}/';
  return normalized.startsWith(root)
      ? normalized.substring(root.length)
      : normalized;
}
