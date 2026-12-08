import '../domain/money.dart';
import '../domain/transaction.dart';
import 'bundle.dart';

/// Amounts at or above this (₹1 crore) are treated as a mis-parse.
const _ceiling = Paise(1000000000);

/// Whether [amount] is believable on its own: above zero, below ₹1 crore.
bool amountInRange(Paise amount) =>
    amount.value > 0 && amount.value < _ceiling.value;

final _balance = RegExp(
  r'(?:(?:avl|avail|available|total avail)\.?\s*)?\bbal(?:ance)?\.?\s*'
  r'[:\-]?\s*(?:is\s*)?'
  r'(?:rs\.?|inr|₹)\s*([\d,]+(?:\.\d+)?)',
  caseSensitive: false,
);
const _amount = r'(?:rs\.?|inr|₹)\s*[\d,]+(?:\.\d+)?';

/// "sent you ₹N" and "sent ₹N to you" are credits; "paid ₹N to X credit card"
/// is a card bill payment, which a `cardPayment` template reads as a credit.
final _debitVerb = RegExp(
  '\\b(?:debited|spent|withdrawn|sent(?! you\\b)(?!\\s*$_amount to you\\b)'
  '|paid(?! you\\b)(?!\\s*$_amount to [^\\n]*? credit card))\\b',
  caseSensitive: false,
);
final _creditVerb = RegExp(
  '\\b(?:credited|received|deposited|refund|paid you\\b|sent you\\b'
  '|sent\\s*$_amount to you\\b)',
  caseSensitive: false,
);

/// The first balance phrase in [text] (`Avl Bal Rs 9,999.00`), or null.
RegExpMatch? balanceMatchIn(String text) => _balance.firstMatch(text);

/// The balance quoted in [text], or null if there is none.
Paise? balanceIn(String text) {
  final match = balanceMatchIn(text);
  return match == null ? null : Paise.tryParseRupees(match.group(1)!);
}

/// The direction the wording of [text] implies, or null when it names both
/// directions or neither.
Direction? verbDirection(String text) {
  final debit = _debitVerb.hasMatch(text);
  final credit = _creditVerb.hasMatch(text);
  if (debit == credit) return null;
  return debit ? Direction.debit : Direction.credit;
}

/// Whether a template's [amount] is believable for [text] (#88): below ₹1
/// crore, not the balance quoted in the same message, and the template's
/// direction agrees with the message's verb. A `cardPayment` template counts
/// as credit.
bool passesSafety(BankTemplate t, Paise amount, String text) {
  if (!amountInRange(amount)) return false;
  if (balanceIn(text) == amount) return false;
  final own = t.kind == TemplateKind.cardPayment
      ? Direction.credit
      : t.direction;
  final verb = verbDirection(text);
  return verb == null || verb == own;
}
