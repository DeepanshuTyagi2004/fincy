import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _committed = [
  'lib/platform/contract.g.dart',
  'android/app/src/main/kotlin/com/fincy/fincy/contract/PlatformContract.g.kt',
  'ios/Runner/PlatformContract.g.swift',
];

void main() {
  test(
    'generated platform contract matches pigeons/platform_contract.dart',
    () {
      // `dart run` bundles the sqlite native assets into `.dart_tool/lib`; two
      // runs at once (parallel test runs in one tree) race on that and one
      // fails. An exclusive file lock makes them take turns. The check itself
      // writes only to its own scratch directory.
      Directory('.dart_tool').createSync();
      final lock = File(
        '.dart_tool/gen_contract.lock',
      ).openSync(mode: FileMode.write)..lockSync(FileLock.blockingExclusive);
      final before = {for (final p in _committed) p: File(p).readAsBytesSync()};
      try {
        final result = Process.runSync('dart', [
          'run',
          'tool/gen_contract.dart',
          '--check',
        ]);
        expect(
          result.exitCode,
          0,
          reason:
              '${result.stdout}${result.stderr}'
              'Run `dart run tool/gen_contract.dart` and commit the output.',
        );
        for (final p in _committed) {
          expect(
            File(p).readAsBytesSync(),
            before[p],
            reason: 'the check must not rewrite $p',
          );
        }
      } finally {
        lock.unlockSync();
        lock.closeSync();
      }
    },
  );
}
