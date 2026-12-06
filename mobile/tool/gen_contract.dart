import 'dart:io';

/// Generated files, relative to the package root, by Pigeon option.
const _outputs = {
  'dart_out': 'lib/platform/contract.g.dart',
  'kotlin_out':
      'android/app/src/main/kotlin/com/fincy/fincy/contract/PlatformContract.g.kt',
  'swift_out': 'ios/Runner/PlatformContract.g.swift',
};

const _input = 'pigeons/platform_contract.dart';

/// Runs Pigeon on `pigeons/platform_contract.dart`. With `--check` it writes
/// to a scratch directory instead and exits 1 if any committed output differs,
/// so contract drift fails `flutter test` and CI.
Future<void> main(List<String> args) async {
  final code = await _run(check: args.contains('--check'));
  exit(code);
}

/// Returns the exit code instead of exiting, so the scratch directory is
/// always removed.
Future<int> _run({required bool check}) async {
  final tmp = check ? _scratch() : null;
  try {
    final paths = {
      for (final e in _outputs.entries)
        e.key: tmp == null ? e.value : '${tmp.path}/${e.value.split('/').last}',
    };
    final result = await Process.run(_dart(), [
      'run',
      'pigeon',
      '--input',
      _input,
      '--kotlin_package',
      'com.fincy.fincy.contract',
      for (final e in paths.entries) ...['--${e.key}', e.value],
    ]);
    if (result.exitCode != 0) {
      stderr
        ..write(result.stdout)
        ..write(result.stderr);
      return result.exitCode;
    }
    if (!check) return 0;
    final drifted = [
      for (final e in _outputs.entries)
        if (!_same(e.value, paths[e.key]!)) e.value,
    ];
    if (drifted.isNotEmpty) {
      stderr.writeln(
        'Contract drift in: ${drifted.join(', ')}. '
        'Run `dart run tool/gen_contract.dart`.',
      );
      return 1;
    }
    return 0;
  } finally {
    tmp?.deleteSync(recursive: true);
  }
}

bool _same(String committed, String generated) {
  final a = File(committed);
  final b = File(generated);
  return a.existsSync() &&
      b.existsSync() &&
      a.readAsStringSync() == b.readAsStringSync();
}

/// A scratch directory inside the package: Pigeon hangs on output paths in the
/// system temp directory.
Directory _scratch() {
  final base = Directory('.dart_tool')..createSync();
  return base.createTempSync('contract_check_');
}

/// `dart` from PATH, else the one next to the Flutter SDK (flutter test may
/// run without the SDK bin on PATH).
String _dart() {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && File('$root/bin/dart').existsSync()) {
    return '$root/bin/dart';
  }
  return 'dart';
}
