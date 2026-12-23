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
  // "from your A/c X to your A/c Y" moves the user's own money.
  if (_betweenOwnAccounts.hasMatch(text)) return null;
  var own = _withoutOtherLeg(_withoutBalanceSign(text), bundle);
  final payeeSide = _withoutPayeeCredit(own);
  if (bundle.debitWords.hasMatch(payeeSide)) own = payeeSide;
  final debit = bundle.debitWords.hasMatch(own);
  final credit = bundle.creditWords.hasMatch(own);
  if (debit == credit) return null;
  return debit ? Direction.debit : Direction.credit;
}

final _betweenOwnAccounts = RegExp(
  r'\bfrom\s+your\s+(?:[\w-]+\s+){0,3}(?:a/c|acct|account|ac)\b'
  r'[^\n]{0,60}?\bto\s+your\s+(?:[\w-]+\s+){0,3}(?:a/c|acct|account|ac)\b',
  caseSensitive: false,
);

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
/// from a/c Y" a credit. The account named first decides, and only when it is
/// the user's: never "RAMESH a/c", "a/c of RAMESH" or a payee with no account.
/// "your" on the second side makes both the user's, so it stays two-sided.
String _withoutOtherLeg(String text, ParserBundle bundle) {
  for (final (leg, first, other) in [
    (_creditLeg, bundle.debitWords, bundle.creditWords),
    (_debitLeg, bundle.creditWords, bundle.debitWords),
  ]) {
    final m = leg.firstMatch(text);
    if (m == null) continue;
    if (_selfTransfer.hasMatch(text)) return text;
    final before = text.substring(0, m.start);
    if (!first.hasMatch(before) || other.hasMatch(before)) continue;
    if (_your.hasMatch(m[0]!)) continue;
    if (_markedOwn.hasMatch(text.substring(m.start))) continue;
    if (!_ownLeg.hasMatch(before) ||
        _someoneElses.hasMatch(before) ||
        _namedOwner(before, bundle)) {
      continue;
    }
    return text.replaceRange(m.start, m.end, ' ');
  }
  return text;
}

/// A message that calls itself a move between the user's own accounts stays
/// two-sided.
final _selfTransfer = RegExp(r'\bself[\s-]?transfer\b', caseSensitive: false);
final _your = RegExp(r'\b(?:your|ur)\b', caseSensitive: false);

/// The second account called the user's after its number: "(your savings
/// account)", "(self)", ", your salary a/c", "of yours".
final _markedOwn = RegExp(
  r'^(?:no\.|[^.;\n]){0,60}?(?:\bof\s+yours\b|,\s*(?:your|ur)\b'
  r'|[(\[][^)\]\n]{0,40}?\b(?:your|ur|self|own)\b)',
  caseSensitive: false,
);

/// Whether a word that is no bank's and no plain word stands right before an
/// account in [before]: "KABIR a/c XX12" is a person's.
bool _namedOwner(String before, ParserBundle bundle) {
  final bankWords = {
    for (final bank in bundle.banks)
      for (final word in '${bank.id} ${bank.name}'.toLowerCase().split(
        RegExp('[^a-z]+'),
      ))
        word,
  };
  return _wordBeforeAccount.allMatches(before).any((m) {
    final word = m[1]!.toLowerCase();
    return !_plainWords.contains(word) && !bankWords.contains(word);
  });
}

final _wordBeforeAccount = RegExp(
  r"\b([a-z]+)(?:'s)?\s+(?:a/c|acct|account|ac)\b\.?\s*(?:no\.?\s*)?[x*.\d]",
  caseSensitive: false,
);

/// Words that may stand before the user's own account.
const _plainWords = {
  'a', 'an', 'the', 'your', 'ur', 'my', 'this', 'from', 'in', 'of', 'to', //
  'for', 'on', 'is', 'and', 'dear', 'customer', 'user', 'sir', 'madam', //
  'bank', 'bk', 'bnk', 'sb', 'savings', 'saving', 'sav', 'current', //
  'salary', 'loan', 'nre', 'nro', 'od', 'cc', 'joint', 'deposit', //
  'alert', 'update', 'info', 'debit', 'credit', 'debited', 'credited', //
  'rs', 'inr', 'upi', 'linked', 'sfb', 'coop', 'op', 'gramin', //
  'payments', 'digital', 'digibank',
};

/// An account named by its number or as "your".
final _ownLeg = RegExp(
  r'\b(?:your|ur)\s+(?:[\w-]+\s+){0,3}(?:a/c|acct|account|ac)\b'
  r'|\b(?:a/c|acct|account|acc|ac|card)\b\.?\s*(?:no\.?\s*)?'
  r'(?:ending\s*(?:with\s*)?)?[x*.\d]',
  caseSensitive: false,
);

/// "RAMESH a/c", "a/c XX12 of RAMESH", "a/c XX12 (RAMESH)", "by RAMESH from
/// a/c": another person's account.
final _someoneElses = RegExp(
  r'\bfrom\s+(?!(?:your|ur|a/c|ac|acct|account)\b)[a-z]+(?:\s+[a-z]+){0,3}?'
  r'\s+(?:a/c|acct|account|ac)\b'
  r'|\b(?:a/c|acct|account|ac)\b\s*(?:no\.?\s*)?[x*.\d-]*\s+of\s+(?!yours\b)'
  r'|\b(?:a/c|acct|account|ac)\b\s*(?:no\.?\s*)?[x*.\d-]+\s*'
  r'\((?!\s*your\b)[a-z][a-z .]*\)'
  r'|\bby\s+(?!(?:your|ur|a/c|ac|acct|account|neft|imps|rtgs|upi|transfer)\b)'
  r'[a-z]+(?:\s+[a-z]+){0,3}?\s+from\s+(?:a/c|acct|account|ac)\b',
  caseSensitive: false,
);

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
