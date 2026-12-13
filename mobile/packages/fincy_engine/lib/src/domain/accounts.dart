/// How far apart a companion SMS and its detailed SMS can arrive and still be
/// one payment.
const companionWindow = Duration(minutes: 10);

final _digits = RegExp(r'^\d{3,}$');

/// True when [a] and [b] each have at least 3 digits and one ends with the
/// other. Some banks mask an account as `773` in one SMS and `2773` in the
/// next, so the shorter value is a suffix of the longer.
bool sameAccount(String? a, String? b) {
  if (a == null || b == null) return false;
  if (!_digits.hasMatch(a) || !_digits.hasMatch(b)) return false;
  return a.endsWith(b) || b.endsWith(a);
}
