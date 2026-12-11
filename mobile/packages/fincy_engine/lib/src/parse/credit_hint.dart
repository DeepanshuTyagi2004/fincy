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

/// The first sentence: up to a newline or a full stop that ends a sentence (not
/// one inside an amount or after an abbreviation such as "a/c", "No." or
/// "Mr."). What follows is a footer ("Get
/// cashback on ...", "For refund queries call ...") and says nothing about this
/// payment.
final _sentenceEnd = RegExp(
  r'\n|(?<!\b(?:a/c|acct|rs|inr|no|nos|ref|txn|amt|mr|mrs|ms|dr|re))\.(?!\d)\s',
  caseSensitive: false,
);

/// What a credit's wording says it is, or null: always null for a debit.
CreditHint? creditHintOf(String text, Direction direction) {
  if (direction != Direction.credit) return null;
  final end = _sentenceEnd.firstMatch(text)?.start ?? text.length;
  final clause = text.substring(0, end);
  for (final (hint, pattern) in _hints) {
    if (pattern.hasMatch(clause)) return hint;
  }
  return null;
}
