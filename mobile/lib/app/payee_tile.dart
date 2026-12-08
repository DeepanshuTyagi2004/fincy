/// FNV-1a over the UTF-16 code units: the same number on every run and every
/// platform, unlike `String.hashCode`, so a payee keeps its tile colour.
int stableHash(String text) {
  var hash = 0x811C9DC5;
  for (final unit in text.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}

/// Up to two capital letters or digits: the first of each of the first two
/// words ("R. Kumar" is RK, "Swiggy" is S). Null when the name has none.
String? initialsOf(String? name) {
  final letters = RegExp(r'[\p{L}\p{N}]', unicode: true);
  final out = StringBuffer();
  for (final word in (name ?? '').split(RegExp(r'\s+'))) {
    final match = letters.firstMatch(word);
    if (match == null) continue;
    out.write(match.group(0)!.toUpperCase());
    if (out.length == 2) break;
  }
  return out.isEmpty ? null : out.toString();
}

/// Which of [count] neutral tile colours a payee gets.
int neutralTileIndex(String? name, int count) => stableHash(name ?? '') % count;
