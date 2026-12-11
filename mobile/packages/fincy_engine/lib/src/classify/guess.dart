import 'merchants.dart';
import 'shop_words.dart';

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

final _notNameChars = RegExp(r'[\d@]');
final _phoneLocalPart = RegExp(r'^\d{10}$');

/// Guesses a category from the payee's name or UPI id: a shop word first,
/// then a person's name or phone number, else none.
CategoryGuess guessCategory({
  String? counterparty,
  String? upiId,
  required ShopWords words,
}) {
  final name = counterparty == null ? '' : cleanPayee(counterparty);
  final nameWords = name.isEmpty ? const <String>[] : name.split(' ');
  final hit = words.weakOrStrongGuess(name);
  if (hit != null) {
    return CategoryGuess(
      category: hit.category,
      reason: GuessReason.shopWord,
      word: hit.word,
    );
  }
  // A name with digits or an @ is a handle, not a person's name.
  final looksLikeName =
      nameWords.length >= 2 &&
      nameWords.length <= 3 &&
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
