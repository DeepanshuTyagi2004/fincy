import '../domain/money.dart';
import '../domain/transaction.dart';
import 'bundle.dart';

/// Amounts at or above this (₹1 crore) are treated as a mis-parse.
const _ceiling = Paise(1000000000);

/// Whether [amount] is believable on its own: above zero, below ₹1 crore.
bool amountInRange(Paise amount) =>
    amount.value > 0 && amount.value < _ceiling.value;

final _balance = RegExp(
  r'(?:(?:avl|avail|available|total avail|clear)\.?\s*)?\bbal(?:ance)?\.?\s*'
  r'(?:(?:in|of)\s+(?:your\s+)?(?:a/c|acct|account)\s*[x*\d]*\s+is\s*)?'
  r'[:\-]?\s*(?:is\s*)?'
  r'(?:rs\.?|inr|₹)\s*:?\s*(\d(?:[\d,]*\d)?(?:\.\d+)?)',
  caseSensitive: false,
);

/// The first balance phrase in [text] (`Avl Bal Rs 9,999.00`), or null.
RegExpMatch? balanceMatchIn(String text) => _balance.firstMatch(text);

/// The balance quoted in [text], or null if there is none.
Paise? balanceIn(String text) {
  final match = balanceMatchIn(text);
  return match == null ? null : Paise.tryParseRupees(match.group(1)!);
}

final _availablePrefix = RegExp(
  r'^(?:avl|avail|available|total avail|clear)\b',
  caseSensitive: false,
);

/// A word that makes the balance after it a figure other than the account's
/// money ("minimum balance", "outstanding balance", "due", a limit).
final _notAccountBalance = RegExp(
  r'\b(?:outstanding|due|min|minimum|limit|lmt)\b[^.\n]*$',
  caseSensitive: false,
);

/// The account balance [text] quotes, to keep with the payment: only an
/// "available" / "clear" balance counts, never an outstanding, due, minimum
/// or limit figure, and never a bare "Bal". A "Dr" after it is money owed (an
/// overdraft), so the balance is negative, as in statements. Null when there
/// is none.
Paise? storedBalanceIn(String text) {
  for (final match in _balance.allMatches(text)) {
    if (!_availablePrefix.hasMatch(match.group(0)!)) continue;
    if (_notAccountBalance.hasMatch(text.substring(0, match.start))) continue;
    final value = Paise.tryParseRupees(match.group(1)!);
    if (value == null || _owedSign.matchAsPrefix(text, match.end) == null) {
      return value;
    }
    return Paise(-value.value);
  }
  return null;
}

/// The "Dr" after a balance, on its own line: never "Dr." opening the next
/// sentence or line.
final _owedSign = RegExp(r'[ \t]*\(?dr\b', caseSensitive: false);

/// The direction the wording of [text] implies, by the bundle's money
/// vocabulary, or null when it names both directions or neither. Read as the
/// account holder sees it: the balance's own CR/DR sign does not count, and
/// in a debit alert neither does the payee's side of it ("debited ... and
/// credited to RAVI", "; RAVI credited", "Cr. to ravi@okaxis"). A credit to
/// an account ("credited to a/c XX5678") may be the user's own, so a message
/// that names one stays two-sided.
Direction? verbDirection(String text, ParserBundle bundle) {
  var own = _withoutBalanceSign(text);
  final payeeSide = _withoutPayeeCredit(own);
  if (bundle.debitWords.hasMatch(payeeSide)) own = payeeSide;
  final debit = bundle.debitWords.hasMatch(own);
  final credit = bundle.creditWords.hasMatch(own);
  if (debit == credit) return null;
  return debit ? Direction.debit : Direction.credit;
}

/// [text] without the balance phrase and the CR/DR sign that may follow it
/// ("Bal INR 10,000.00 CR").
String _withoutBalanceSign(String text) {
  final balance = balanceMatchIn(text);
  if (balance == null) return text;
  final sign = _balanceSign.matchAsPrefix(text, balance.end);
  return text.replaceRange(balance.start, sign?.end ?? balance.end, ' ');
}

final _balanceSign = RegExp(r'\s*\(?(?:cr|dr)\b\.?\)?', caseSensitive: false);

/// [text] without the credit words that describe the payee's side of a
/// payment: "credited to RAVI", "Cr. to ravi@okaxis" (not "to your a/c" or
/// "to A/c XX5678"), and "; RAVI credited" in a clause naming no account.
String _withoutPayeeCredit(String text) => text
    .replaceAll(_creditToPayee, ' ')
    .replaceAllMapped(
      _payeeCreditedClause,
      (m) => _namesAccount.hasMatch(m[1]!) ? m[0]! : ';${m[1]} ',
    );

final _creditToPayee = RegExp(
  r'\b(?:cr\.?|credited)(?=\s+to\s+(?!(?:your|ur|a/c|ac|acct|account|card)\b'
  r'|[x*]+\d))',
  caseSensitive: false,
);
final _payeeCreditedClause = RegExp(
  r';([^;\n]{1,60}?)\bcredited\b',
  caseSensitive: false,
);
final _namesAccount = RegExp(
  r'\b(?:your|ur|a/c|ac|acct|account|card)\b|[x*]+\d',
  caseSensitive: false,
);

/// Whether a template's [amount] is believable for [text] (#88): below ₹1
/// crore, not the balance quoted in the same message, and the template's
/// direction agrees with the message's verb. A `cardPayment` template counts
/// as credit.
bool passesSafety(
  BankTemplate t,
  Paise amount,
  String text,
  ParserBundle bundle,
) {
  if (!amountInRange(amount)) return false;
  if (balanceIn(text) == amount) return false;
  final own = t.kind == TemplateKind.cardPayment
      ? Direction.credit
      : t.direction;
  final verb = verbDirection(text, bundle);
  return verb == null || verb == own;
}
