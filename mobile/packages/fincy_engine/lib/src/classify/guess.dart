import 'income_words.dart';
import 'merchants.dart';
import 'shop_words.dart';

/// Why a category was guessed.
enum GuessReason { shopWord, person, company, none }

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
  if (_looksLikePerson(counterparty, upiId, nameWords)) {
    return const CategoryGuess(
      category: 'personal_transfer',
      reason: GuessReason.person,
    );
  }
  return const CategoryGuess._none();
}

bool _looksLikePerson(
  String? counterparty,
  String? upiId,
  List<String> nameWords,
) {
  final looksLikeName =
      nameWords.length >= 2 &&
      nameWords.length <= 3 &&
      !_notNameChars.hasMatch(counterparty!);
  final phone =
      upiId != null && _phoneLocalPart.hasMatch(upiId.split('@').first);
  return looksLikeName || phone;
}

/// Guesses an income category for a credit from the payer: a company-like
/// name is salary, a person's name or phone number is from friends and
/// family, else none. Like [guessCategory], it never sets a category.
CategoryGuess guessIncomeCategory({String? counterparty, String? upiId}) {
  if (counterparty != null && looksLikeCompany(counterparty)) {
    return const CategoryGuess(category: 'salary', reason: GuessReason.company);
  }
  final name = counterparty == null ? '' : cleanPayee(counterparty);
  final nameWords = name.isEmpty ? const <String>[] : name.split(' ');
  if (_looksLikePerson(counterparty, upiId, nameWords)) {
    return const CategoryGuess(
      category: 'from_people',
      reason: GuessReason.person,
    );
  }
  return const CategoryGuess._none();
}
