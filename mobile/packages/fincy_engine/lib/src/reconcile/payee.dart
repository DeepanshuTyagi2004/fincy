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

/// What tells two payee spellings apart: the merchant directory and the shop
/// words.
final class PayeeBook {
  const PayeeBook(this.merchants, this.words);

  final MerchantDirectory merchants;
  final ShopWords words;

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
  /// messages are two payments. Only three cases count: two different
  /// directory merchants of different families (neither name holds the other
  /// merchant's name or alias: "Swiggy" and "Swiggy Instamart" are one
  /// family); two different UPI ids; two different person names (first names
  /// differ, and neither is inside the other side's UPI handle). Anything else
  /// is "cannot tell" and no conflict: banks and apps spell one payee
  /// differently ("BUNDL TECHNOLOGIES" and "Swiggy"), and refusing there
  /// would count one payment twice. The same merchant never conflicts.
  bool conflict(Payee a, Payee b) {
    final ma = merchants.match(counterparty: a.name, upiId: a.upi);
    final mb = merchants.match(counterparty: b.name, upiId: b.upi);
    if (ma != null && mb != null) {
      return ma.id != mb.id &&
          !merchants.mentions(a.name, mb) &&
          !merchants.mentions(b.name, ma);
    }
    final (ua, ub) = (_upi(a.upi), _upi(b.upi));
    if (ua != null && ub != null && ua != ub) return true;
    if (ma != null || mb != null) return false;
    final (fa, fb) = (firstName(a.name), firstName(b.name));
    return fa != null &&
        fb != null &&
        fa != fb &&
        _personLike(a.name) &&
        _personLike(b.name) &&
        !nameInHandle(a.name, b.upi) &&
        !nameInHandle(b.name, a.upi);
  }
}

String? _upi(String? upi) {
  final clean = upi?.replaceAll(RegExp(r'\s+'), '').toLowerCase();
  return clean == null || clean.isEmpty ? null : clean;
}
