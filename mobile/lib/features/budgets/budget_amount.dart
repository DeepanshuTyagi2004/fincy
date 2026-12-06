/// The most a budget can be: 1,00,00,000 rupees, in paise.
const int maxBudgetPaise = 1000000000;

final _rupees = RegExp(r'^(\d{0,8})(?:\.(\d{0,2}))?$');

/// Rupees typed as `1500`, `1500.50`, `5.` or `.5` to integer paise, or null when blank,
/// negative, zero, malformed or above [maxBudgetPaise]. Integer maths only,
/// so no float ever touches the amount.
int? parseBudgetPaise(String input) {
  final match = _rupees.firstMatch(input.trim());
  if (match == null) return null;
  final whole = match.group(1)!;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  final paise =
      (whole.isEmpty ? 0 : int.parse(whole)) * 100 + int.parse(fraction);
  return paise == 0 || paise > maxBudgetPaise ? null : paise;
}
