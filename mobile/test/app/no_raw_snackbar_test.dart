import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every snackbar goes through `showFincySnack`, so they all look and last the
/// same. Only the helper itself may build a `SnackBar`.
void main() {
  test('no raw SnackBar outside the Fincy snack helper', () {
    const helper = 'features/shell/fincy_snack.dart';
    final raw = RegExp(r'SnackBar\(|\.showSnackBar\(');
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.endsWith(helper)) continue;
      if (raw.hasMatch(entity.readAsStringSync())) offenders.add(entity.path);
    }
    expect(offenders, isEmpty);
  });
}
