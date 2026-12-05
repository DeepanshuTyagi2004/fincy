import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'generated platform contract matches pigeons/platform_contract.dart',
    () {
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
    },
  );
}
