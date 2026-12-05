import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// UI_RULES.md §2 and §6: features and widgets use tokens only. A digit
/// counts as a numeric literal only when it is not part of a name (`Space.s8`).
final _banned = <String, RegExp>{
  'raw colour': RegExp(r'Color\(\s*0x'),
  'Color.fromARGB': RegExp(r'Color\s*\.\s*fromARGB\s*\('),
  'Color.fromRGBO': RegExp(r'Color\s*\.\s*fromRGBO\s*\('),
  'Colors.*': RegExp(r'\bColors\.'),
  'fontSize': RegExp(r'\bfontSize\s*:'),
  'numeric EdgeInsets': RegExp(
    r'EdgeInsets\s*\.\s*(all|only|symmetric|fromLTRB)\s*\([^)]*(?<![\w.])\d',
  ),
};

List<String> scan(Iterable<File> files) {
  final hits = <String>[];
  for (final file in files) {
    final text = file.readAsStringSync();
    _banned.forEach((name, pattern) {
      for (final match in pattern.allMatches(text)) {
        final line = '\n'.allMatches(text.substring(0, match.start)).length + 1;
        hits.add('${file.path}:$line: $name');
      }
    });
  }
  return hits;
}

Iterable<File> dartFilesIn(Directory dir) => dir.existsSync()
    ? dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
    : const <File>[];

void main() {
  test('lib/features and lib/widgets contain no raw style values', () {
    final files = [
      ...dartFilesIn(Directory('lib/features')),
      ...dartFilesIn(Directory('lib/widgets')),
    ];
    expect(scan(files), isEmpty);
  });

  test('the scanner catches each banned pattern', () {
    final dir = Directory.systemTemp.createTempSync('no_raw_style');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/bad.dart')
      ..writeAsStringSync('''
const a = Color(0xFF000000);
final b = Colors.red;
final c = TextStyle(fontSize: 12);
final d = EdgeInsets.all(8);
final e = EdgeInsets.symmetric(horizontal: 12);
final g = Color.fromARGB(255, 0, 0, 0);
final h = Color.fromRGBO(0, 0, 0, 1);
final i = EdgeInsets.symmetric(
  horizontal: 16,
);
final f = EdgeInsets.only(left: 4);
final ok = EdgeInsets.all(Space.s8);
''');
    final hits = scan([file]);
    expect(hits, hasLength(9));
    expect(hits.any((h) => h.contains(':14:')), isFalse);
  });
}
