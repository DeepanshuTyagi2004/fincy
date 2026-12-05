/// Money as integer paise. Never use `double` for amounts.
extension type const Paise(int value) {
  static final RegExp _amount = RegExp(
    r'^(\d+|\d{1,2}(,\d{2})*,\d{3}|\d{1,3}(,\d{3})+)(\.(\d{1,2}))?$',
  );

  /// Parses a rupee amount such as `1,00,000.00` or `499`; null if malformed.
  static Paise? tryParseRupees(String text) {
    final match = _amount.firstMatch(text);
    if (match == null) return null;
    final rupees = int.parse(match.group(1)!.replaceAll(',', ''));
    final paise = int.parse((match.group(5) ?? '').padRight(2, '0'));
    return Paise(rupees * 100 + paise);
  }

  Paise operator +(Paise other) => Paise(value + other.value);
}
