import 'dart:convert';

import 'merchants.dart' show categoryKeys;

final _entryShape = RegExp(r'^[A-Z]+( [A-Z]+)*$');

final class _Entry {
  const _Entry(this.category, this.words, this.letters);

  final String category;
  final int words;
  final int letters;

  /// Whether this entry beats [other] by the conflict rule: more words, then
  /// more letters.
  bool longerThan(_Entry other) =>
      words != other.words ? words > other.words : letters > other.letters;

  bool sameSize(_Entry other) =>
      words == other.words && letters == other.letters;
}

/// The bundled shop-word library (`assets/parser/shop_words.json`). A strong
/// word sorts a payment on its own; a weak word only suggests a category; a
/// name is a common given name or surname that must never be read as a shop.
///
/// Every entry is a whole word or a space-joined phrase of whole words, and
/// is matched against a cleaned payee (see `cleanPayee`) as whole words only.
final class ShopWords {
  ShopWords._(this._strong, this._weak, this.names)
    : _weakWords = {for (final e in _weak) ...e.$2.split(' ')},
      _maxStrong = _longest(_strong.keys),
      _maxWeak = _longest(_weak.map((e) => e.$2));

  /// A library with no entries.
  static final ShopWords empty = ShopWords._(const {}, const [], const {});

  /// Throws [FormatException] on bad JSON, a wrong version, a missing or
  /// mistyped key, an unknown category, an entry that is not upper-case
  /// letters and single spaces, or an entry listed twice.
  factory ShopWords.fromJson(String json) {
    final root = _expect<Map<String, Object?>>(jsonDecode(json), 'shop words');
    if (root['version'] != 1) {
      throw const FormatException('shop words: unsupported version');
    }
    final seen = <String>{};
    final strong = <String, _Entry>{};
    final weak = <(String, String)>[];
    for (final (section, isStrong) in [('strong', true), ('weak', false)]) {
      final byCategory = _expect<Map<String, Object?>>(root[section], section);
      for (final MapEntry(key: category, value: raw) in byCategory.entries) {
        if (!categoryKeys.contains(category)) {
          throw FormatException('unknown category $category');
        }
        for (final item in _expect<List<Object?>>(raw, '$section $category')) {
          final entry = _expect<String>(item, 'entry');
          _checkShape(entry);
          if (!seen.add(entry)) {
            throw FormatException('entry $entry is listed twice');
          }
          if (isStrong) {
            strong[entry] = _Entry(
              category,
              entry.split(' ').length,
              entry.replaceAll(' ', '').length,
            );
          } else {
            weak.add((category, entry));
          }
        }
      }
    }
    final names = <String>{};
    for (final item in _expect<List<Object?>>(root['names'], 'names')) {
      final name = _expect<String>(item, 'name');
      _checkShape(name);
      names.add(name);
    }
    return ShopWords._(strong, weak, names);
  }

  final Map<String, _Entry> _strong;

  /// Weak entries as (category, entry), in file order.
  final List<(String, String)> _weak;
  final Set<String> _weakWords;
  final int _maxStrong;
  final int _maxWeak;

  /// Common given names and surnames; a payee word in it is never a shop word.
  final Set<String> names;

  /// The category of the strong entry in [cleaned], or null. When several
  /// entries match, the longest wins (in words, then in letters); an exact tie
  /// between different categories gives null.
  String? strongCategory(String cleaned) {
    String? best;
    _Entry? bestEntry;
    var tied = false;
    for (final phrase in _phrases(cleaned, _maxStrong)) {
      final entry = _strong[phrase];
      if (entry == null) continue;
      if (bestEntry == null || entry.longerThan(bestEntry)) {
        best = entry.category;
        bestEntry = entry;
        tied = false;
      } else if (entry.sameSize(bestEntry) && entry.category != best) {
        tied = true;
      }
    }
    return tied ? null : best;
  }

  /// The guess for an unsorted payee: the strong entry that sorts it, else a
  /// weak one (the one with most words; then the first in file order).
  /// [word] is the matched entry in title case.
  ({String category, String word})? weakOrStrongGuess(String cleaned) {
    final strong = strongCategory(cleaned);
    if (strong != null) {
      // The longest matching strong entry of that category.
      _Entry? best;
      String? word;
      for (final phrase in _phrases(cleaned, _maxStrong)) {
        final entry = _strong[phrase];
        if (entry != null &&
            entry.category == strong &&
            (best == null || entry.longerThan(best))) {
          best = entry;
          word = phrase;
        }
      }
      return (category: strong, word: _titleCase(word!));
    }
    final phrases = _phrases(cleaned, _maxWeak).toSet();
    (String, String)? best;
    for (final candidate in _weak) {
      if (!phrases.contains(candidate.$2)) continue;
      if (best == null || _wordCount(candidate.$2) > _wordCount(best.$2)) {
        best = candidate;
      }
    }
    return best == null ? null : (category: best.$1, word: _titleCase(best.$2));
  }

  /// Whether [word] is a word of a weak entry.
  bool isWeak(String word) => _weakWords.contains(word);

  /// Whether [word] is in the `names` list.
  bool isName(String word) => names.contains(word);
}

/// Every run of whole words in [cleaned], up to [maxWords] long.
Iterable<String> _phrases(String cleaned, int maxWords) sync* {
  final words = cleaned.toUpperCase().split(' ');
  for (var i = 0; i < words.length; i++) {
    for (var n = 1; n <= maxWords && i + n <= words.length; n++) {
      yield words.sublist(i, i + n).join(' ');
    }
  }
}

int _longest(Iterable<String> entries) =>
    entries.fold(0, (max, e) => _wordCount(e) > max ? _wordCount(e) : max);

int _wordCount(String entry) => entry.split(' ').length;

String _titleCase(String upper) =>
    upper.split(' ').map((w) => w[0] + w.substring(1).toLowerCase()).join(' ');

void _checkShape(String entry) {
  if (!_entryShape.hasMatch(entry)) {
    throw FormatException('entry "$entry": upper-case letters and spaces only');
  }
}

T _expect<T>(Object? value, String what) {
  if (value is T) return value;
  throw FormatException('$what: expected $T');
}
