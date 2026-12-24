import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// UI_RULES.md §2 and §6 plus the owner rule of 2026-12-06: no magic numbers in
/// UI code. Sizes, spacing, radii, durations, opacities, blur, offsets and
/// scales all come from the tokens in `lib/app/theme/`. A digit counts as a
/// numeric literal only when it is not part of a name (`Space.s8`). `0`, `1`,
/// `0.0`, `1.0` and `double.infinity` are allowed.
const _lit =
    r'(?<![\w.])(?!(?:[01](?:\.0+)?)(?![\w.]))-?(?:\d+\.\d*|\.\d+|\d+)';

/// A call whose arguments are checked: [head] matches the name and the opening
/// parenthesis, [args] runs on the call's own arguments up to the matching
/// closing parenthesis. Arguments of nested calls are blanked out, so
/// `SizedBox(child: Text(style: TextStyle(height: 2)), height: 8)` flags the
/// 8 only, and a nested call cannot hide a literal behind its `)`.
class _Call {
  const _Call(this.head, this.args);
  final RegExp head;
  final RegExp args;
}

final _plain = <String, RegExp>{
  'raw colour': RegExp(r'Color\(\s*0x'),
  'Color.fromARGB': RegExp(r'Color\s*\.\s*fromARGB\s*\('),
  'Color.fromRGBO': RegExp(r'Color\s*\.\s*fromRGBO\s*\('),
  'Colors.*': RegExp(r'\bColors\.'),
  'fontSize': RegExp(r'\bfontSize\s*:'),
  'numeric Radius': RegExp(
    r'\b(?:Border)?Radius\s*\.\s*circular\s*\(\s*' + _lit,
  ),
  'numeric blur or spread': RegExp(
    r'\b(?:blurRadius|spreadRadius)\s*:\s*' + _lit,
  ),
  'numeric Duration': RegExp(r'\bDuration\s*\(\s*\w+\s*:\s*' + _lit),
  'numeric opacity': RegExp(
    r'\.\s*(?:withValues\s*\(\s*alpha\s*:|withOpacity\s*\()\s*' + _lit,
  ),
  'numeric strokeWidth': RegExp(r'\bstrokeWidth\s*:\s*' + _lit),
  'numeric maxLines': RegExp(r'\bmaxLines\s*:\s*' + _lit),
  'numeric elevation': RegExp(r'\belevation\s*:\s*' + _lit),
  // The look Mono replaced: these parts are gone and stay gone.
  'old look import': RegExp(
    r'''import\s+'[^']*/(?:orb|rings|satellite|dot_arc|dot_digits|dot_meter|'''
    r'''fluted_hero|line_chart|fincy_flight|flip_card|dot_matrix)\.dart';''',
  ),
};

final _calls = <String, _Call>{
  'numeric EdgeInsets': _Call(
    RegExp(
      r'EdgeInsets(?:Directional)?\s*\.\s*(?:all|only|symmetric|fromLTRB)\s*\(',
    ),
    RegExp(r'(?<![\w.])\d'),
  ),
  'numeric SizedBox size': _Call(
    RegExp(r'\bSizedBox(?:\s*\.\s*(?:square|expand))?\s*\('),
    RegExp(r'\b(?:width|height|dimension)\s*:\s*' + _lit),
  ),
  'numeric Offset or Size': _Call(
    RegExp(r'\b(?:Offset|Size)\s*\('),
    RegExp(_lit),
  ),
  'numeric BoxConstraints': _Call(
    RegExp(r'\bBoxConstraints(?:\s*\.\s*\w+)?\s*\('),
    RegExp(r'\b(?:min|max)(?:Width|Height)\s*:\s*' + _lit),
  ),
  'numeric Icon size': _Call(
    RegExp(r'\bIcon\s*\('),
    RegExp(r'\bsize\s*:\s*' + _lit),
  ),
  'numeric border width': _Call(
    RegExp(r'\b(?:BorderSide|Border\s*\.\s*all)\s*\('),
    RegExp(r'\bwidth\s*:\s*' + _lit),
  ),
  'numeric Size.square or fromHeight': _Call(
    RegExp(r'\bSize\s*\.\s*(?:square|fromHeight|fromWidth)\s*\('),
    RegExp(_lit),
  ),
  'numeric Positioned offset': _Call(
    RegExp(r'\bPositioned(?:Directional)?(?:\s*\.\s*\w+)?\s*\('),
    RegExp(r'\b(?:left|top|right|bottom|start|end|width|height)\s*:\s*' + _lit),
  ),
};

/// The call's arguments from [from] (just after its `(`) to the matching `)`,
/// with everything inside nested parentheses replaced by spaces.
String _ownArguments(String text, int from) {
  final out = StringBuffer();
  var depth = 1;
  for (var i = from; i < text.length; i++) {
    final ch = text[i];
    if (ch == '(') {
      depth++;
      out.write(depth == 2 ? ch : ' ');
    } else if (ch == ')') {
      depth--;
      if (depth == 0) break;
      out.write(depth == 1 ? ch : ' ');
    } else {
      out.write(depth == 1 ? ch : ' ');
    }
  }
  return out.toString();
}

Set<String> get _ruleNames => {..._plain.keys, ..._calls.keys};

List<String> scan(Iterable<File> files) {
  final hits = <String>[];
  for (final file in files) {
    final text = file.readAsStringSync();
    int lineOf(int offset) =>
        '\n'.allMatches(text.substring(0, offset)).length + 1;
    _plain.forEach((name, pattern) {
      for (final match in pattern.allMatches(text)) {
        hits.add('${file.path}:${lineOf(match.start)}: $name');
      }
    });
    _calls.forEach((name, call) {
      for (final match in call.head.allMatches(text)) {
        if (call.args.hasMatch(_ownArguments(text, match.end))) {
          hits.add('${file.path}:${lineOf(match.start)}: $name');
        }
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
final n1 = SizedBox(child: Padding(padding: p), height: 8);
final ic = Icon(Icons.add, size: 20);
final sw = CircularProgressIndicator(strokeWidth: 2);
final bs = BorderSide(color: c, width: 2);
final ba = Border.all(width: 3);
final el = Material(elevation: 4);
final sq = Size.square(48);
final sh = Size.fromHeight(56);
final po = Positioned(top: 8, child: x);
final ml = Text(x, maxLines: 2);
import '../widgets/orb.dart';
''');
    final okFile = File('${dir.path}/ok.dart')
      ..writeAsStringSync('''
final a = SizedBox(height: 0, width: double.infinity);
final ml = Text(x, maxLines: 1);
final ml2 = Text(x, maxLines: Sizes.payeeMaxLines);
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
final l = SizedBox(child: Text(style: TextStyle(height: 2)), height: Space.s8);
final m = Icon(Icons.add, size: Sizes.tileIcon);
final n = CircularProgressIndicator(strokeWidth: Sizes.spinnerStroke);
final o = BorderSide(color: c, width: 1);
final q = Material(elevation: 0);
final r = Size.square(Sizes.tile);
final t = Positioned(top: Space.s8, left: 0, child: x);
import '../widgets/refresh_pill.dart';
''');
    final hits = scan([file]);
    expect(hits.any((h) => h.contains(':12:')), isFalse);
    for (final name in _ruleNames) {
      expect(hits.any((h) => h.endsWith(name)), isTrue, reason: name);
    }
    expect(hits, hasLength(37));
    expect(scan([okFile]), isEmpty);
  });
}
