import 'name_words.dart';
import 'shop_words.dart';

/// Shortest word that can be learned or matched against a custom name.
const minWordLetters = 4;

/// Payees a word needs, all in one category, before it is learned.
const _minLearnPayees = 2;

/// One spend payment the user sorted (by hand or by a rule).
final class LearnSample {
  const LearnSample({
    required this.payeeKey,
    required this.cleanedName,
    required this.category,
  });

  /// `payeeKeyOf` of the payment: distinct payees are counted by it.
  final String payeeKey;

  /// `cleanPayee` of the payee's name.
  final String cleanedName;
  final String category;
}

/// Whether [word] may be matched: long enough, and not a given name or a
/// stop word.
bool _usable(String word, ShopWords words) =>
    word.length >= minWordLetters &&
    !words.isName(word) &&
    !stopWords.contains(word.toLowerCase());

/// Whether [word] may be learned: [_usable], and not a weak shop word.
bool _learnable(String word, ShopWords words) =>
    _usable(word, words) && !words.isWeak(word);

/// The words the user's own sorting teaches: a word maps to category C when at
/// least 2 distinct payees with that word were put in C and none was put in
/// another category. Keys are upper case.
Map<String, String> learnWords(Iterable<LearnSample> samples, ShopWords words) {
  final seen = <String, Map<String, Set<String>>>{};
  for (final s in samples) {
    for (final w in s.cleanedName.split(' ')) {
      if (!_learnable(w, words)) continue;
      seen
          .putIfAbsent(w, () => {})
          .putIfAbsent(s.category, () => {})
          .add(s.payeeKey);
    }
  }
  return {
    for (final MapEntry(key: w, value: byCategory) in seen.entries)
      if (byCategory.length == 1 &&
          byCategory.values.single.length >= _minLearnPayees)
        w: byCategory.keys.single,
  };
}

/// The words of the custom categories' names, each mapped to its category id.
/// A word shared by two categories is left out: it points nowhere.
Map<String, String> customNameWords(
  Iterable<({String id, String name})> customs,
  ShopWords words,
) {
  final owner = <String, String?>{};
  for (final c in customs) {
    final mine = {
      for (final w in c.name.toUpperCase().split(RegExp('[^A-Z]+')))
        if (_usable(w, words)) w,
    };
    for (final w in mine) {
      owner[w] = owner.containsKey(w) ? null : c.id;
    }
  }
  return {for (final MapEntry(key: w, value: id) in owner.entries) w: ?id};
}

/// The category [wordsOfName] points to by the longest matching word of
/// [table], or null when none matches or the longest ties across categories.
String? longestWordCategory(
  Iterable<String> wordsOfName,
  Map<String, String> table,
) {
  if (table.isEmpty) return null;
  String? best;
  var bestLetters = 0;
  var tied = false;
  for (final w in wordsOfName) {
    final category = table[w];
    if (category == null) continue;
    if (w.length > bestLetters) {
      best = category;
      bestLetters = w.length;
      tied = false;
    } else if (w.length == bestLetters && category != best) {
      tied = true;
    }
  }
  return tied ? null : best;
}
