import '../domain/money.dart';
import '../domain/transaction.dart';
import 'account_mentions.dart';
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
  r'(?:rs\.?|inr|₹)\s*:?\s*(\d(?:[\d,]*\d)?(?:\.\d+)?|\.\d{1,2}(?!\d))',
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
  final accounts = accountMentions(text, bundle.bankWords);
  // "from your A/c X to your A/c Y" moves the user's own money.
  if (_betweenOwnAccounts(accounts)) return null;
  // "to your loan a/c X from A/c Y" pays the loan from Y, whatever says
  // "to your".
  if (_paysInto(accounts) && _moneyOut.hasMatch(text)) {
    return Direction.debit;
  }
  var own = _withoutOtherLeg(_withoutBalanceSign(text), bundle);
  final payeeSide = _withoutPayeeCredit(own);
  if (bundle.debitWords.hasMatch(payeeSide)) own = payeeSide;
  final debit = bundle.debitWords.hasMatch(own);
  final credit = bundle.creditWords.hasMatch(own);
  if (debit == credit) return null;
  return debit ? Direction.debit : Direction.credit;
}

final _moneyOut = RegExp(
  r'\b(?:debited|transferred|sent|paid)\b',
  caseSensitive: false,
);

bool _paysInto(List<AccountMention> accounts) =>
    accounts.any((a) => a.purpose && a.moneyTo) &&
    accounts.any((a) => !a.purpose && a.moneyFrom);

bool _betweenOwnAccounts(List<AccountMention> accounts) {
  int? from;
  for (final m in accounts) {
    if (m.role != AccountRole.own) continue;
    if (m.moneyTo && from != null && m.at - from < 100) return true;
    if (m.moneyFrom) from = m.at;
  }
  return false;
}

/// [text] without the balance phrase and the CR/DR sign that may follow it
/// ("Bal INR 10,000.00 CR").
String _withoutBalanceSign(String raw) {
  final text = raw.replaceAll(_signedBalance, ' ');
  final balance = balanceMatchIn(text);
  if (balance == null) return text;
  final sign = _balanceSign.matchAsPrefix(text, balance.end);
  return text.replaceRange(balance.start, sign?.end ?? balance.end, ' ');
}

/// A balance with its sign and no currency ("Bal 4100.00 CR").
final _signedBalance = RegExp(
  r'\bbal(?:ance)?\.?\s*:?\s*(?:(?:rs\.?|inr|₹)\s*)?[\d,]+\.\d{2}\s*'
  r'\(?(?:cr|dr)\b\.?\)?',
  caseSensitive: false,
);

/// [text] without the other account's side of a transfer: "a/c X is debited
/// ... and credited to a/c Y" is a debit of X, and "credited ... and debited
/// from a/c Y" a credit. The account named first decides, and only when it may
/// be the user's: never "RAMESH a/c", "a/c of RAMESH" or a payee with no
/// account. A second account that is the user's too keeps it two-sided.
String _withoutOtherLeg(String text, ParserBundle bundle) {
  List<AccountMention>? accounts;
  for (final (leg, first, other) in [
    (_creditLeg, bundle.debitWords, bundle.creditWords),
    (_debitLeg, bundle.creditWords, bundle.debitWords),
  ]) {
    final m = leg.firstMatch(text);
    if (m == null) continue;
    if (_selfTransfer.hasMatch(text)) return text;
    final before = text.substring(0, m.start);
    if (!first.hasMatch(before) || other.hasMatch(before)) continue;
    accounts ??= accountMentions(text, bundle.bankWords);
    var mine = false;
    var plain = false;
    var person = false;
    AccountMention? second;
    for (final a in accounts) {
      if (a.at >= m.start) {
        second = a;
        break;
      }
      mine |= a.role == AccountRole.own;
      person |= a.person;
      plain |=
          a.role == AccountRole.own ||
          a.role == AccountRole.unclear && a.ending != null;
    }
    if (second?.role == AccountRole.own || !plain || person && !mine) continue;
    return text.replaceRange(m.start, m.end, ' ');
  }
  return text;
}

/// A message that calls itself a move between the user's own accounts stays
/// two-sided.
final _selfTransfer = RegExp(r'\bself[\s-]?transfer\b', caseSensitive: false);

/// "and credited to a/c Y", "& Acct Y credited", "and UTIB A/c linked to Y is
/// credited".
final _creditLeg = RegExp(
  r'(?:\band|&)\s+(?:credited\s+to\s+(?:your\s+)?(?:a/c|acct|account|ac)\b'
  r'|(?:[a-z]{4}\s+)?(?:your\s+)?(?:a/c|acct|account|ac)\b'
  r'(?:(?!\.\s)[^\n]){0,70}?\bcredited\b)',
  caseSensitive: false,
);
final _debitLeg = RegExp(
  r'(?:\band|&)\s+(?:is\s+)?debited\s+from\s+(?:your\s+)?'
  r'(?:a/c|acct|account|ac)\b',
  caseSensitive: false,
);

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
