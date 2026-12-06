/// The most a budget can be: 1,00,00,000 rupees, in paise.
const int maxBudgetPaise = 1000000000;

final _rupees = RegExp(r'^(\d{1,8})(?:\.(\d{1,2}))?$');

/// Rupees typed as `1500` or `1500.50` to integer paise, or null when blank,
/// negative, zero, malformed or above [maxBudgetPaise]. Integer maths only,
/// so no float ever touches the amount.
int? parseBudgetPaise(String input) {
  final match = _rupees.firstMatch(input.trim());
  if (match == null) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  final paise = int.parse(match.group(1)!) * 100 + int.parse(fraction);
  return paise == 0 || paise > maxBudgetPaise ? null : paise;
}
