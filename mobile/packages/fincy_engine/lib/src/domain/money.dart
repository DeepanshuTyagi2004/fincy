/// Money as integer paise. Never use `double` for amounts.
extension type const Paise(int value) {
  static const int _maxInt = 9223372036854775807;

  static final RegExp _amount = RegExp(
    r'^(\d+|\d{1,2}(,\d{2})*,\d{3}|\d{1,3}(,\d{3})+)(\.(\d{1,2}))?$',
  );

  /// Parses a rupee amount such as `1,00,000.00` or `499`; null if malformed.
  static Paise? tryParseRupees(String text) {
    // Banks write fifty paise as ".50".
    final match = _amount.firstMatch(text.startsWith('.') ? '0$text' : text);
    if (match == null) return null;
    // tryParse is null for digit strings beyond 64 bits.
    final rupees = int.tryParse(match.group(1)!.replaceAll(',', ''));
    if (rupees == null) return null;
    final paise = int.parse((match.group(5) ?? '').padRight(2, '0'));
    // Checked before multiplying: Dart ints wrap silently on overflow.
    if (rupees > (_maxInt - paise) ~/ 100) return null;
    return Paise(rupees * 100 + paise);
  }

  Paise operator +(Paise other) => Paise(value + other.value);
}
