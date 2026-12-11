import '../classify/income_words.dart';
import '../classify/merchants.dart';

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

/// A name that reads as a person: one to three words, no digits or `@`, and
/// no company word ("RAVI", "Dr Ravi Kumar"; not "BUNDL TECHNOLOGIES").
bool _personLike(String? name) {
  if (name == null || _digitOrAt.hasMatch(name) || looksLikeCompany(name)) {
    return false;
  }
  final words = cleanPayee(name).split(' ').where((w) => w.isNotEmpty).length;
  return words >= 1 && words <= 3;
}

/// Whether [a] and [b] confidently name two different payees, so two messages
/// are two payments. Only three cases count: two different directory
/// merchants; two different UPI ids; two different person names (first names
/// differ, and neither is inside the other side's UPI handle). Anything else
/// is "cannot tell" and is not a conflict: banks and apps spell one payee
/// differently ("BUNDL TECHNOLOGIES" and "Swiggy"), and refusing there would
/// count one payment twice. The same directory merchant never conflicts.
bool payeesConflict(Payee a, Payee b, MerchantDirectory merchants) {
  final ma = merchants.match(counterparty: a.name, upiId: a.upi);
  final mb = merchants.match(counterparty: b.name, upiId: b.upi);
  if (ma != null && mb != null) return ma.id != mb.id;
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

String? _upi(String? upi) {
  final clean = upi?.replaceAll(RegExp(r'\s+'), '').toLowerCase();
  return clean == null || clean.isEmpty ? null : clean;
}
