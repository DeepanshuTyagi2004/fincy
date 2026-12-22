import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `tool/java17.sh` runs `npm test`'s Gradle step on a Java that Gradle 8.14
/// can run on (#88).
void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('fincy_java'));
  tearDown(() => dir.deleteSync(recursive: true));

  /// A JDK whose `java -version` says [version].
  String jdk(String name, String version) {
    final java = File('${dir.path}/$name/bin/java')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '#!/bin/sh\necho \'openjdk version "$version"\' >&2\n',
      );
    Process.runSync('chmod', ['+x', java.path]);
    return '${dir.path}/$name';
  }

  /// Runs the script around a command that prints the JAVA_HOME it got.
  ProcessResult run(String javaHome) => Process.runSync(
    'sh',
    ['../tool/java17.sh', 'sh', '-c', r'printf %s "$JAVA_HOME"'],
    environment: {
      'JAVA_HOME': javaHome,
      // No JDK of this machine may be found.
      'JAVA_HOME_TOOL': '${dir.path}/none',
      'JVM_DIR': '${dir.path}/jvm',
    },
  );

  test('an installed Java 17 is used instead of a newer default', () {
    final seventeen = jdk('jvm/java-17-openjdk', '17.0.12');
    final result = run(jdk('newest', '25.0.1'));
    expect(result.exitCode, 0);
    expect(result.stdout, seventeen);
  });

  test('without 17, a Java that Gradle can run on is left alone', () {
    final twentyOne = jdk('current', '21.0.2');
    expect(run(twentyOne).stdout, twentyOne);
  });

  test('without either, it says what to install', () {
    final result = run(jdk('newest', '25.0.1'));
    expect(result.exitCode, 1);
    expect(result.stderr, contains('Install JDK 17'));
    expect(result.stdout, isEmpty);
  });

  test('npm test runs Gradle through it', () {
    expect(
      File('../package.json').readAsStringSync(),
      contains('sh ../../tool/java17.sh ./gradlew :app:testDebugUnitTest'),
    );
  });
}
