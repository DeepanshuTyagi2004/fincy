import 'dart:convert';

import 'merchants.dart' show categoryKeys;

final _entryShape = RegExp(r'^[A-Z]+( [A-Z]+)*$');

/// One library entry, indexed by its phrase.
final class _Entry {
  _Entry(this.category, this.phrase, this.order)
    : words = phrase.split(' ').length,
      letters = phrase.replaceAll(' ', '').length;

  final String category;
  final String phrase;
  final int words;
  final int letters;

  /// Position in the file; breaks ties of weak entries.
  final int order;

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
/// is matched against a payee name as whole words only. The input is upper
/// cased on the way in, so a raw name works as well as `cleanPayee` output.
/// The shortest strong word read inside a longer word.
const _minStem = 4;

/// Letters a glued word must have beyond the strong word inside it.
const _minRest = 3;

/// Strong words too short or too common as word parts to read inside a
/// longer word.
const _riskyStems = {
  'MART',
  'RENT',
  'TOUR',
  'TOURS',
  'CARE',
  'MILK',
  'BUSES',
  'CHAI',
  'MESS',
  'ROLLS',
};

/// Weak words that still name a category when glued into a brand
/// ("FOODCODE"); on their own they stay a weak guess.
const _weakStems = {'FOOD'};

final class ShopWords {
  ShopWords._(this._strong, this._weak, this.names)
    : _weakWords = {for (final e in _weak.values) ...e.phrase.split(' ')},
      _maxStrong = _longest(_strong.values),
      _maxWeak = _longest(_weak.values);

  /// A library with no entries.
  static final ShopWords empty = ShopWords._(const {}, const {}, const {});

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
    final weak = <String, _Entry>{};
    var order = 0;
    for (final (section, into) in [('strong', strong), ('weak', weak)]) {
      final byCategory = _expect<Map<String, Object?>>(root[section], section);
      for (final MapEntry(key: category, value: raw) in byCategory.entries) {
        if (!categoryKeys.contains(category)) {
          throw FormatException('unknown category $category');
        }
        for (final item in _expect<List<Object?>>(raw, '$section $category')) {
          final phrase = _expect<String>(item, 'entry');
          _checkShape(phrase);
          if (!seen.add(phrase)) {
            throw FormatException('entry $phrase is listed twice');
          }
          into[phrase] = _Entry(category, phrase, order++);
        }
      }
    }
    final names = <String>{};
    for (final item in _expect<List<Object?>>(root['names'], 'names')) {
      final name = _expect<String>(item, 'name');
      _checkShape(name);
      names.add(name);
    }
    for (final MapEntry(key: phrase, value: entry) in strong.entries) {
      if (entry.words == 1 && names.contains(phrase)) {
        throw FormatException('strong word $phrase is also in names');
      }
    }
    return ShopWords._(strong, weak, names);
  }

  final Map<String, _Entry> _strong;
  final Map<String, _Entry> _weak;
  final Set<String> _weakWords;
  final int _maxStrong;
  final int _maxWeak;

  /// Strong single words that can sit glued inside a brand name ("FOODCODE",
  /// "PIZZAHUB"), longest first. Short or ambiguous stems are left out: they
  /// start too many unrelated words ("RENTOKIL", "MARTINEZ", "CAREERS").
  late final List<_Entry> _stems = [
    for (final e in _strong.values)
      if (e.words == 1 &&
          e.letters >= _minStem &&
          !_riskyStems.contains(e.phrase))
        e,
    for (final w in _weakStems) ?_weak[w],
  ]..sort((a, b) => b.letters.compareTo(a.letters));

  late final Set<String> _tradeWords = {
    for (final e in [..._strong.values, ..._weak.values])
      ...e.phrase.split(' '),
  }.difference(names);

  /// Whether [word] says what a shop sells or is, not whose it is: "MEDICALS",
  /// "STORE", "TEA".
  bool isTradeWord(String word) => _tradeWords.contains(word.toUpperCase());

  /// Common given names and surnames; a payee word in it is never a shop word.
  final Set<String> names;

  /// The best strong entry in [words], or null: none matches, or different
  /// categories tie exactly.
  _Entry? _bestStrong(List<String> words) {
    _Entry? best;
    var tied = false;
    for (final phrase in _phrases(words, _maxStrong)) {
      final entry = _strong[phrase];
      if (entry == null) continue;
      if (best == null || entry.longerThan(best)) {
        best = entry;
        tied = false;
      } else if (entry.sameSize(best) && entry.category != best.category) {
        tied = true;
      }
    }
    return tied ? null : best;
  }

  /// The category of the strong entry in [cleaned], or null. When several
  /// entries match, the longest wins (in words, then in letters); an exact tie
  /// between different categories gives null.
  String? strongCategory(String cleaned) =>
      _bestStrong(_wordsOf(cleaned))?.category;

  /// How many words the strong entry that sorts [cleaned] has; 0 when none
  /// does.
  int strongWordCount(String cleaned) =>
      _bestStrong(_wordsOf(cleaned))?.words ?? 0;

  /// The guess for an unsorted payee: the strong entry that sorts it, else a
  /// weak one. Weak entries only ever guess, never sort; among several the one
  /// with most words wins, then the first in file order. [word] is the matched
  /// entry in title case.
  ({String category, String word})? weakOrStrongGuess(String cleaned) {
    final words = _wordsOf(cleaned);
    final strong = _bestStrong(words);
    if (strong != null) {
      return (category: strong.category, word: _titleCase(strong.phrase));
    }
    _Entry? best;
    for (final phrase in _phrases(words, _maxWeak)) {
      final entry = _weak[phrase];
      if (entry == null) continue;
      if (best == null ||
          entry.words > best.words ||
          (entry.words == best.words && entry.order < best.order)) {
        best = entry;
      }
    }
    if (best != null) {
      return (category: best.category, word: _titleCase(best.phrase));
    }
    return _compoundGuess(words);
  }

  /// A strong word glued to the start or end of one longer word, with at
  /// least [_minRest] letters left over ("FOODCODE" → food): a guess only,
  /// never a sort, since the brand may mean something else. A given name is
  /// never read this way.
  ({String category, String word})? _compoundGuess(List<String> words) {
    for (final word in words) {
      if (names.contains(word)) continue;
      for (final stem in _stems) {
        if (word.length - stem.letters < _minRest) continue;
        if (word.startsWith(stem.phrase) || word.endsWith(stem.phrase)) {
          return (category: stem.category, word: _titleCase(stem.phrase));
        }
      }
    }
    return null;
  }

  /// Whether [word] is a word of a weak entry.
  bool isWeak(String word) => _weakWords.contains(word);

  /// Whether [word] is in the `names` list.
  bool isName(String word) => names.contains(word);
}

List<String> _wordsOf(String cleaned) => cleaned.toUpperCase().split(' ');

/// Every run of whole words in [words], up to [maxWords] long.
Iterable<String> _phrases(List<String> words, int maxWords) sync* {
  for (var i = 0; i < words.length; i++) {
    for (var n = 1; n <= maxWords && i + n <= words.length; n++) {
      yield words.sublist(i, i + n).join(' ');
    }
  }
}

int _longest(Iterable<_Entry> entries) =>
    entries.fold(0, (max, e) => e.words > max ? e.words : max);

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
