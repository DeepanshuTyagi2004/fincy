import '../domain/transaction.dart';

final _hints = <(CreditHint, RegExp)>[
  (
    CreditHint.refund,
    RegExp(r'\b(?:refund(?:ed)?|reversed|reversal)\b', caseSensitive: false),
  ),
  (
    CreditHint.salary,
    RegExp(
      r'\bsalary\b(?!\s+(?:a/c|account))|\bpayroll\b|\bsal\.?\s*cr\b',
      caseSensitive: false,
    ),
  ),
  (
    CreditHint.dividend,
    RegExp(r'\b(?:dividend|redemption)\b', caseSensitive: false),
  ),
  (CreditHint.cashback, RegExp(r'\bcash\s?back\b', caseSensitive: false)),
  (
    CreditHint.interest,
    RegExp(
      r'\binterest\b(?!\s*rate)|\bint\.?\s*(?:pd|paid|cr|credited)\b',
      caseSensitive: false,
    ),
  ),
];

/// What a credit's wording says it is, or null: always null for a debit.
CreditHint? creditHintOf(String text, Direction direction) {
  if (direction != Direction.credit) return null;
  for (final (hint, pattern) in _hints) {
    if (pattern.hasMatch(text)) return hint;
  }
  return null;
}
