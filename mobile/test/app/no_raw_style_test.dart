import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// UI_RULES.md §2 and §6 plus the owner rule of 2026-12-06: no magic numbers in
/// UI code. Sizes, spacing, radii, durations, opacities, blur, offsets and
/// scales all come from the tokens in `lib/app/theme/`. A digit counts as a
/// numeric literal only when it is not part of a name (`Space.s8`). `0`, `1`,
/// `0.0`, `1.0` and `double.infinity` are allowed.
const _lit =
    r'(?<![\w.])(?!(?:[01](?:\.0+)?)(?![\w.]))-?(?:\d+\.\d*|\.\d+|\d+)';

final _banned = <String, RegExp>{
  'raw colour': RegExp(r'Color\(\s*0x'),
  'Color.fromARGB': RegExp(r'Color\s*\.\s*fromARGB\s*\('),
  'Color.fromRGBO': RegExp(r'Color\s*\.\s*fromRGBO\s*\('),
  'Colors.*': RegExp(r'\bColors\.'),
  'fontSize': RegExp(r'\bfontSize\s*:'),
  'numeric EdgeInsets': RegExp(
    r'EdgeInsets\s*\.\s*(all|only|symmetric|fromLTRB)\s*\([^)]*(?<![\w.])\d',
  ),
  'numeric SizedBox size': RegExp(
    r'\bSizedBox(?:\s*\.\s*(?:square|expand))?\s*\([^)]*\b(?:width|height|dimension)\s*:\s*' +
        _lit,
  ),
  'numeric Radius': RegExp(
    r'\b(?:Border)?Radius\s*\.\s*circular\s*\(\s*' + _lit,
  ),
  'numeric Offset or Size': RegExp(r'\b(?:Offset|Size)\s*\([^)]*' + _lit),
  'numeric blur or spread': RegExp(
    r'\b(?:blurRadius|spreadRadius)\s*:\s*' + _lit,
  ),
  'numeric Duration': RegExp(r'\bDuration\s*\(\s*\w+\s*:\s*' + _lit),
  'numeric opacity': RegExp(
    r'\.\s*(?:withValues\s*\(\s*alpha\s*:|withOpacity\s*\()\s*' + _lit,
  ),
  'numeric BoxConstraints': RegExp(
    r'\bBoxConstraints(?:\s*\.\s*\w+)?\s*\([^)]*\b(?:min|max)(?:Width|Height)\s*:\s*' +
        _lit,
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
final s1 = SizedBox(height: 12);
final s2 = SizedBox.square(dimension: 46);
final s3 = SizedBox(width: 8.5, child: x);
final r1 = Radius.circular(12);
final r2 = BorderRadius.circular(30);
final o1 = Offset(0, 12);
final o2 = Offset(.5 * w, 0);
final z1 = Size(320, 568);
final bl = BoxShadow(blurRadius: 32);
final sp = BoxShadow(spreadRadius: 2);
final du = Duration(milliseconds: 560);
final ds = Duration(seconds: 20);
final w1 = c.withValues(alpha: .9);
final w2 = c.withOpacity(0.5);
final b1 = BoxConstraints(minHeight: 48);
final b2 = BoxConstraints(maxWidth: 600, minWidth: 0);
final b3 = BoxConstraints.tightFor(width: 1, height: 1);
final b4 = BoxConstraints(minWidth: 0, maxHeight: 12.5);
''');
    final okFile = File('${dir.path}/ok.dart')
      ..writeAsStringSync('''
final a = SizedBox(height: 0, width: double.infinity);
final b = SizedBox.square(dimension: Sizes.tile);
final c = Radius.circular(Radii.card);
final d = Offset(0, GlassTokens.shadowOffsetY);
final e = Duration(milliseconds: 0);
final f = Duration.zero;
final g = color.withValues(alpha: 0);
final h = color.withValues(alpha: 1.0);
final i = BoxConstraints(minHeight: Space.minTarget, maxWidth: 1);
final j = Size(0.0, 1);
final k = SizedBox(height: Space.s12 * 2);
''');
    final hits = scan([file]);
    expect(hits.any((h) => h.contains(':12:')), isFalse);
    for (final name in _banned.keys) {
      expect(hits.any((h) => h.endsWith(name)), isTrue, reason: name);
    }
    expect(hits, hasLength(26));
    expect(scan([okFile]), isEmpty);
  });
}
