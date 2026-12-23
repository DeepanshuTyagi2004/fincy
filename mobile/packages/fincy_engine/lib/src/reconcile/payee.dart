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

/// Words in front of a shop's name that are no part of it.
const _filler = {'new', 'shree', 'shri', 'sri', 'sree', 'the', 'and', 'jai'};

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
bool _wordInHandle(String? name, String? upi) =>
    upi != null && _inHandle(_nameWords(name), upi);

bool _inHandle(Set<String> words, String upi) {
  final handle = upi
      .toLowerCase()
      .split('@')
      .first
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
  return words.any(handle.contains);
}

/// Words that make a name a bank, an account or a way of paying, not a party.
final _notAParty = RegExp(
  r'\b(bank|a/?c|acct|account|self|own|neft|imps|rtgs|upi|transfer)\b',
  caseSensitive: false,
);

/// What identifies the party [p] names: words of its name and UPI handle, and
/// the number of a phone-number handle. A name in [banks] identifies nobody.
({Set<String> words, Set<String> numbers}) _partyIds(
  Payee p,
  Set<String> banks,
) {
  final words = <String>{};
  final numbers = <String>{};
  final name = p.name;
  final named = name != null && name.contains('@');
  if (name != null && !named && !_notAParty.hasMatch(name)) {
    words.addAll(_nameWords(name).difference(banks));
  }
  for (final upi in [if (named) name, p.upi]) {
    if (upi == null) continue;
    final handle = upi.toLowerCase().split('@').first;
    final letters = handle.replaceAll(RegExp(r'[^a-z]'), '');
    final digits = handle.replaceAll(RegExp(r'[^0-9]'), '');
    if (_notAParty.hasMatch(handle)) continue;
    if (letters.length >= 3) {
      words.add(letters);
    } else if (digits.isNotEmpty) {
      numbers.add(digits);
    }
  }
  return (words: words, numbers: numbers);
}

bool _overlap(Set<String> a, Set<String> b) =>
    a.any((x) => b.any((y) => x.contains(y) || y.contains(x)));

/// Whether [a] and [b], the two other parties of a possible self-transfer,
/// are both named and not as one party (#208). Stricter than
/// [PayeeBook.conflict], where "cannot tell" covers one payment spelt by two
/// apps: here a shop and a person differ. One shared word (or one inside the
/// other) is one party, and a phone number cannot be compared with a name.
bool differentParties(Payee a, Payee b, {Set<String> banks = const {}}) {
  final (x, y) = (_partyIds(a, banks), _partyIds(b, banks));
  if (_overlap(x.numbers, y.numbers)) return false;
  if (x.words.isNotEmpty && y.words.isNotEmpty) {
    return !_overlap(x.words, y.words);
  }
  return x.numbers.isNotEmpty && y.numbers.isNotEmpty;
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

  /// Whether [p] may be what the user calls a person in their contacts
  /// ("Mummy"): a name that is no UPI id, known merchant, company, shop or
  /// known given name ("Ravi Kumar" is more likely the payee's own name).
  bool mayBeContact(ResolvedPayee p) {
    final name = p.payee.name;
    return name != null &&
        p.merchant == null &&
        _upiOf(p.payee) == null &&
        !_personLike(name) &&
        !looksLikeCompany(name) &&
        words.weakOrStrongGuess(cleanPayee(name)) == null;
  }

  /// Whether [a] and [b] name one payee: a shared name word (not one that
  /// only says what the shop is), the same UPI id or the same directory
  /// merchant. Null when they cannot be compared: one
  /// names no payee, a UPI id stands against a plain name, or a wallet or
  /// bill-pay service says nothing of who was paid.
  bool? agrees(ResolvedPayee a, ResolvedPayee b) {
    final (ma, mb) = (a.merchant, b.merchant);
    if ((ma?.intermediary ?? false) || (mb?.intermediary ?? false)) return null;
    final (ua, ub) = (_upiOf(a.payee), _upiOf(b.payee));
    if (ua != null && ub != null) return ua == ub;
    if (ma != null && mb != null) {
      return merchants.rootId(ma) == merchants.rootId(mb) ||
          merchants.mentions(a.payee.name, mb) ||
          merchants.mentions(b.payee.name, ma);
    }
    final (x, y) = (_shopName(a.payee.name), _shopName(b.payee.name));
    if (x.isNotEmpty && y.isNotEmpty) {
      // "Sharma Medicals" and "Gupta Medicals" share only their trade. A name
      // that is nothing else is compared as it stands.
      final (ownX, ownY) = (_ownWords(x), _ownWords(y));
      return ownX.isEmpty || ownY.isEmpty
          ? _sameName(x, y)
          : _sameName(ownX, ownY);
    }
    final named = x.isNotEmpty ? x : y;
    final upi = ua ?? ub;
    return upi != null && _inHandle(_ownWords(named), upi) ? true : null;
  }

  /// [words] without those that say what a shop is or that it is a company.
  Set<String> _ownWords(Set<String> words) => {
    for (final w in words)
      if (!this.words.isTradeWord(w) && !looksLikeCompany(w)) w,
  };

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
    final (ua, ub) = (_upiOf(a.payee), _upiOf(b.payee));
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

/// The words of [name] that [PayeeBook.agrees] compares: none when it is a UPI
/// id, no filler, "Laxmi" read as "Lakshmi".
Set<String> _shopName(String? name) {
  if (name == null || name.contains('@')) return const {};
  final words = {
    for (final w in _nameWords(name)) w == 'laxmi' ? 'lakshmi' : w,
  };
  final own = words.difference(_filler);
  return own.isEmpty ? words : own;
}

/// Whether [a] and [b] share a word: the whole of it, or its first four
/// letters or more ("RAMES" cut short, never "Ram" for "Ramesh").
bool _sameName(Set<String> a, Set<String> b) => a.any(
  (x) => b.any(
    (y) =>
        x == y ||
        x.length >= 4 && y.startsWith(x) ||
        y.length >= 4 && x.startsWith(y),
  ),
);

String? _upi(String? upi) {
  final clean = upi?.replaceAll(RegExp(r'\s+'), '').toLowerCase();
  return clean == null || clean.isEmpty ? null : clean;
}

/// The UPI id of [p]: some readings hold it where the name goes.
String? _upiOf(Payee p) =>
    _upi(p.upi) ?? ((p.name?.contains('@') ?? false) ? _upi(p.name) : null);
