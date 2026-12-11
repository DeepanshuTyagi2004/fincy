import '../classify/income_words.dart';
import '../classify/merchants.dart';
import '../classify/shop_words.dart';

/// Honorifics skipped before a payee's first name ("Dr Ravi" is "ravi").
const _honorifics = {
  'dr',
  'mr',
  'mrs',
  'ms',
  'miss',
  'shri',
  'sri',
  'smt',
  'm/s',
};

/// Who a message says was paid: a name, a UPI id, or both.
typedef Payee = ({String? name, String? upi});

/// The first word of [name] that is not an honorific, lower-cased and without
/// punctuation; null when there is none.
String? firstName(String? name) {
  if (name == null) return null;
  for (final raw in name.toLowerCase().split(RegExp(r'\s+'))) {
    final word = raw.replaceAll(RegExp(r'\.+$'), '');
    if (word.isEmpty || _honorifics.contains(word)) continue;
    final clean = word.replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (clean.isNotEmpty) return clean;
  }
  return null;
}

/// Whether [name] names the holder of [upi]: its first name (three letters or
/// more) is inside the UPI id's handle ("Ravi" and `ravi.k@okbank`).
bool nameInHandle(String? name, String? upi) {
  final first = firstName(name);
  if (first == null || first.length < 3 || upi == null) return false;
  final handle = upi.toLowerCase().split('@').first;
  return handle.replaceAll(RegExp(r'[^a-z0-9]'), '').contains(first);
}

final _digitOrAt = RegExp(r'[\d@]');

/// Spellings of one given name that count as one word.
const _sameWord = {
  'mohd': 'mohammed',
  'mohammad': 'mohammed',
  'md': 'mohammed',
};

/// The words of [name] that can identify a person: three letters or more,
/// honorifics skipped, "Mohd", "Mohammad" and "Md" read as "Mohammed".
Set<String> _nameWords(String? name) => {
  if (name != null)
    for (final raw in name.toLowerCase().split(RegExp(r'[^a-z0-9/]+')))
      if (!_honorifics.contains(raw) && raw.replaceAll('/', '').length >= 3)
        _sameWord[raw] ?? raw,
};

/// Whether a word of [name] is inside the handle of [upi].
bool _wordInHandle(String? name, String? upi) {
  if (upi == null) return false;
  final handle = upi
      .toLowerCase()
      .split('@')
      .first
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
  return _nameWords(name).any(handle.contains);
}

/// A payee read once: its directory merchant, if it has one.
typedef ResolvedPayee = ({Payee payee, Merchant? merchant});

/// What tells two payee spellings apart: the merchant directory and the shop
/// words.
final class PayeeBook {
  const PayeeBook(this.merchants, this.words);

  final MerchantDirectory merchants;
  final ShopWords words;

  ResolvedPayee resolve(Payee payee) => (
    payee: payee,
    merchant: merchants.match(counterparty: payee.name, upiId: payee.upi),
  );

  /// A name that reads as a person: no digits or `@`, no company, strong or
  /// weak shop word, and a first name (honorifics skipped) that is a known
  /// given name ("RAVI KUMAR", "Dr Ravi"; not "SHARMAJI" or "Sharma Ji
  /// Stores"). An unknown name is never assumed to be a person.
  bool _personLike(String? name) {
    final first = firstName(name);
    return name != null &&
        first != null &&
        !_digitOrAt.hasMatch(name) &&
        !looksLikeCompany(name) &&
        words.names.contains(first.toUpperCase()) &&
        words.weakOrStrongGuess(cleanPayee(name)) == null;
  }

  /// Whether [a] and [b] confidently name two different payees, so two
  /// messages are two payments. Only three cases count:
  /// - two directory merchants of different families (a `parent` chain, or one
  ///   name holding the other merchant's name or alias, joins a family),
  ///   neither of them an intermediary such as a wallet or bill-pay service,
  ///   whose name says nothing about who was finally paid;
  /// - two different UPI ids (unless one side is such an intermediary);
  /// - with [people] on, two person names that share no word and where no word
  ///   of either is inside the other's UPI handle ("Sharma Rahul" and "Rahul
  ///   Sharma" are one person). Pass [people] false for a name a notification
  ///   app took from the user's contacts.
  /// Anything else is "cannot tell" and no conflict: banks and apps spell one
  /// payee differently ("BUNDL TECHNOLOGIES" and "Swiggy"), and refusing there
  /// would count one payment twice.
  bool conflict(ResolvedPayee a, ResolvedPayee b, {bool people = true}) {
    final (ma, mb) = (a.merchant, b.merchant);
    if ((ma?.intermediary ?? false) || (mb?.intermediary ?? false)) {
      return false;
    }
    if (ma != null && mb != null) {
      return merchants.rootId(ma) != merchants.rootId(mb) &&
          !merchants.mentions(a.payee.name, mb) &&
          !merchants.mentions(b.payee.name, ma);
    }
    final (ua, ub) = (_upi(a.payee.upi), _upi(b.payee.upi));
    if (ua != null && ub != null && ua != ub) return true;
    if (!people || ma != null || mb != null) return false;
    final (na, nb) = (a.payee.name, b.payee.name);
    return _personLike(na) &&
        _personLike(nb) &&
        _nameWords(na).intersection(_nameWords(nb)).isEmpty &&
        !_wordInHandle(na, b.payee.upi) &&
        !_wordInHandle(nb, a.payee.upi);
  }
}

String? _upi(String? upi) {
  final clean = upi?.replaceAll(RegExp(r'\s+'), '').toLowerCase();
  return clean == null || clean.isEmpty ? null : clean;
}
