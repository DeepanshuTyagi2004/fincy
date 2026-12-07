import 'dart:io';

import 'package:test/test.dart';

const _pureDirs = [
  'domain',
  'privacy',
  'parse',
  'reconcile',
  'ingest',
  'classify',
  'patterns',
  'scan',
];

void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('engine stays free of Flutter, dio and print', () {
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final banned in [
        'package:flutter',
        'dart:ui',
        'package:dio',
        'print(',
      ]) {
        expect(
          source.contains(banned),
          isFalse,
          reason: '${file.path} contains $banned',
        );
      }
    }
  });

  test('pure modules never reach store, pipeline or drift', () {
    final pureFiles = files.where(
      (f) => _pureDirs.any(
        (dir) => f.path.replaceAll('\\', '/').contains('lib/src/$dir/'),
      ),
    );
    for (final file in pureFiles) {
      final source = file.readAsStringSync();
      for (final banned in ['/store/', '/pipeline/', 'package:drift']) {
        expect(
          source.contains(banned),
          isFalse,
          reason: '${file.path} contains $banned',
        );
      }
    }
  });
}
