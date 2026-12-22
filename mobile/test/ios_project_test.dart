import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Nothing in CI builds the iOS app, so these catch the two mistakes that
/// stop it compiling (audit #22).
void main() {
  final project = File(
    'ios/Runner.xcodeproj/project.pbxproj',
  ).readAsStringSync();

  test('every Swift file of the app is compiled', () {
    final files = Directory('ios/Runner')
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .where((name) => name.endsWith('.swift'));
    expect(files, isNotEmpty);
    for (final name in files) {
      expect(
        project,
        contains(
          RegExp(
            '^\\s*\\w+ /\\* ${RegExp.escape(name)} in Sources \\*/,',
            multiLine: true,
          ),
        ),
        reason: '$name is not in the Runner target',
      );
    }
  });

  test('the target is at least iOS 15, which Firebase needs', () {
    final targets = RegExp(
      r'IPHONEOS_DEPLOYMENT_TARGET = (\d+)',
    ).allMatches(project).map((m) => int.parse(m[1]!));
    expect(targets, isNotEmpty);
    expect(targets, everyElement(greaterThanOrEqualTo(15)));
  });
}
