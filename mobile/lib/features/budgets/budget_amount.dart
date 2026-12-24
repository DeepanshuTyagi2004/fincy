import 'package:flutter/services.dart';

/// The most a budget can be: 1,00,00,000 rupees, in paise.
const int maxBudgetPaise = 1000000000;

final _rupees = RegExp(r'^(\d{0,8})(?:\.(\d{0,2}))?$');

/// The digits of an amount being typed, grouped the Indian way (`12,000`),
/// with the caret kept after the same digit.
final budgetGrouping = TextInputFormatter.withFunction((_, next) {
  final plain = next.text.replaceAll(',', '');
  final shown = groupRupees(plain);
  if (shown == next.text) return next;
  final end = next.selection.end.clamp(0, next.text.length);
  var digits = next.text.substring(0, end).replaceAll(',', '').length;
  var at = 0;
  for (; at < shown.length && digits > 0; at++) {
    if (shown[at] != ',') digits--;
  }
  return TextEditingValue(
    text: shown,
    selection: TextSelection.collapsed(offset: at),
  );
});

/// [plain] digits with an optional decimal part, the rupees grouped.
String groupRupees(String plain) {
  final dot = plain.indexOf('.');
  final whole = dot < 0 ? plain : plain.substring(0, dot);
  if (whole.length <= 3) return plain;
  final head = whole
      .substring(0, whole.length - 3)
      .replaceAllMapped(RegExp(r'\B(?=(\d{2})+$)'), (_) => ',');
  return '$head,${whole.substring(whole.length - 3)}'
      '${dot < 0 ? '' : plain.substring(dot)}';
}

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
