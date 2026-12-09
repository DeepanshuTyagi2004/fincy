import 'merchants.dart';

/// Why a category was guessed.
enum GuessReason { shopWord, person, none }

/// A guess for an unsorted payee. A guess never sets a category: it only
/// decides what a question suggests.
final class CategoryGuess {
  const CategoryGuess({this.category, required this.reason, this.word});

  const CategoryGuess._none() : this(reason: GuessReason.none);

  final String? category;
  final GuessReason reason;

  /// The shop word that matched, in title case ("Kirana"), for the reason
  /// line. Null unless [reason] is [GuessReason.shopWord].
  final String? word;
}

/// Shop words wider than the auto-sorting `keywordCategory`. Checked in
/// order, so the first listed word that appears in the name wins.
const _shopWords = <(String, List<String>)>[
  ('groceries', ['KIRANA', 'STORE', 'MART', 'GENERAL', 'PROVISION']),
  (
    'food',
    ['CAFE', 'DHABA', 'SWEETS', 'BAKERY', 'TIFFIN', 'RESTAURANT', 'HOTEL'],
  ),
  ('health', ['MEDICAL', 'CHEMIST', 'PHARMA', 'CLINIC', 'HOSPITAL', 'DENTAL']),
  ('fuel', ['FUELS', 'PETROL', 'FILLING']),
  (
    'shopping',
    ['TRADERS', 'ENTERPRISES', 'GARMENTS', 'FASHION', 'ELECTRONICS', 'MOBILE'],
  ),
  ('other', ['SALON', 'PARLOUR']),
  ('transport', ['AUTO', 'CAB', 'TRAVELS']),
];

final _notNameChars = RegExp(r'[\d@]');
final _phoneLocalPart = RegExp(r'^\d{10}$');

String _titleCase(String upper) => upper[0] + upper.substring(1).toLowerCase();

/// Guesses a category from the payee's name or UPI id: a shop word first,
/// then a person's name or phone number, else none.
CategoryGuess guessCategory({String? counterparty, String? upiId}) {
  final name = counterparty == null ? '' : cleanPayee(counterparty);
  final words = name.isEmpty ? const <String>[] : name.split(' ');
  for (final (category, list) in _shopWords) {
    for (final word in list) {
      if (words.contains(word)) {
        return CategoryGuess(
          category: category,
          reason: GuessReason.shopWord,
          word: _titleCase(word),
        );
      }
    }
  }
  // A name with digits or an @ is a handle, not a person's name.
  final looksLikeName =
      words.length >= 2 &&
      words.length <= 3 &&
      !_notNameChars.hasMatch(counterparty!);
  final phone =
      upiId != null && _phoneLocalPart.hasMatch(upiId.split('@').first);
  if (looksLikeName || phone) {
    return const CategoryGuess(
      category: 'personal_transfer',
      reason: GuessReason.person,
    );
  }
  return const CategoryGuess._none();
}
