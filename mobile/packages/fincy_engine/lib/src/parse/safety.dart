import '../domain/money.dart';
import '../domain/transaction.dart';
import 'account_mentions.dart';
import 'bundle.dart';
import 'generic.dart' show paidYou;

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
/// that names one stays two-sided. [bankWords] are the sending bank's own
/// ([BankInfo.words]), and [found] the accounts of [text] when the caller has
/// them already.
Direction? verbDirection(
  String text,
  ParserBundle bundle, [
  Set<String> bankWords = const {},
  List<AccountMention>? found,
]) {
  // "Asha paid you ₹20": the money came in, whatever "paid" says alone. Only
  // when those words hold the amount read and nothing else says money left.
  final toYou = paidYou(text);
  if (toYou != null &&
      !bundle.debitWords.hasMatch(
        text.replaceRange(toYou.start, toYou.end, ' '),
      )) {
    return Direction.credit;
  }
  // "from your A/c X to your A/c Y" moves the user's own money.
  if (_fromYoursToYours.hasMatch(text)) return null;
  final accounts =
      found ??
      accountMentions(text, bankWords: bankWords, anyBank: bundle.bankWords);
  // "transferred to your loan a/c X from A/c Y" pays the loan from Y, whatever
  // says "to your".
  if (_paysInto(accounts)) return Direction.debit;
  var own = _withoutOtherLeg(_withoutBalanceSign(text), bundle, bankWords);
  final payeeSide = _withoutPayeeCredit(own);
  if (bundle.debitWords.hasMatch(payeeSide)) own = payeeSide;
  final debit = bundle.debitWords.hasMatch(own);
  final credit = bundle.creditWords.hasMatch(own);
  // "debited from a/c X to your savings a/c Y" does too.
  if (debit == credit || debit && _paysOwnAccount(accounts)) return null;
  return debit ? Direction.debit : Direction.credit;
}

final _fromYoursToYours = RegExp(
  r'\bfrom\s+your\s+(?:[\w-]+\s+){0,3}(?:a/c|acct|account|ac)\b'
  r'[^\n]{0,60}?\bto\s+your\s+(?:[\w-]+\s+){0,3}(?:a/c|acct|account|ac)\b',
  caseSensitive: false,
);

/// "debited from A/c X ... to your savings A/c Y".
bool _paysOwnAccount(List<AccountMention> accounts) {
  int? from;
  for (final a in accounts) {
    if (a.side == MoneySide.out) {
      from = a.at;
    } else if (a.side == MoneySide.into &&
        a.yours &&
        a.masked &&
        !a.card &&
        !a.purpose &&
        from != null &&
        a.at - from < 100) {
      return true;
    }
  }
  return false;
}

bool _paysInto(List<AccountMention> accounts) =>
    accounts.any(
      (a) =>
          a.purpose && a.side == MoneySide.into && _sentTo.contains(a.movedBy),
    ) &&
    accounts.any((a) => !a.purpose && !a.someones && a.side == MoneySide.out);

const _sentTo = {'transferred', 'sent', 'paid'};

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
/// not said to be someone else's: never "from RAMESH a/c", "a/c of RAMESH" or
/// a payee with no account. A second account that is the user's too keeps it
/// two-sided.
String _withoutOtherLeg(
  String text,
  ParserBundle bundle,
  Set<String> bankWords,
) {
  for (final (leg, first, other) in [
    (_creditLeg, bundle.debitWords, bundle.creditWords),
    (_debitLeg, bundle.creditWords, bundle.debitWords),
  ]) {
    final m = leg.firstMatch(text);
    if (m == null) continue;
    if (_selfTransfer.hasMatch(text)) return text;
    final before = text.substring(0, m.start);
    if (!first.hasMatch(before) || other.hasMatch(before)) continue;
    if (_your.hasMatch(m[0]!) || !_ownLeg.hasMatch(before)) continue;
    final accounts = accountMentions(
      text,
      bankWords: bankWords,
      anyBank: bundle.bankWords,
    );
    final firstSide = accounts.where((a) => a.at < m.start);
    final second = accounts.where((a) => a.at >= m.start).firstOrNull;
    if (firstSide.any((a) => a.someones) || (second?.yours ?? false)) continue;
    return text.replaceRange(m.start, m.end, ' ');
  }
  return text;
}

final _your = RegExp(r'\b(?:your|ur)\b', caseSensitive: false);

/// An account named by its number or as "your".
final _ownLeg = RegExp(
  r'\b(?:your|ur)\s+(?:[\w-]+\s+){0,3}(?:a/c|acct|account|ac)\b'
  r'|\b(?:a/c|acct|account|acc|ac|card)\b\.?\s*(?:no\.?\s*)?'
  r'(?:ending\s*(?:with\s*)?)?[x*.\d]',
  caseSensitive: false,
);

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
  ParserBundle bundle, [
  Set<String> bankWords = const {},
]) {
  if (!amountInRange(amount)) return false;
  if (balanceIn(text) == amount) return false;
  final own = t.kind == TemplateKind.cardPayment
      ? Direction.credit
      : t.direction;
  final verb = verbDirection(text, bundle, bankWords);
  return verb == null || verb == own;
}
