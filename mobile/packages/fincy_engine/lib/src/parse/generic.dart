import '../domain/counterparty.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import 'credit_hint.dart';
import 'safety.dart';

/// Template id stamped on facts read by [readGeneric]. The reading is a
/// best guess, so consumers treat it as unsure (#85).
const genericTemplateId = 'generic';

final _currency = RegExp(
  r'\b(?:rs\.?|inr|₹)\s*([\d,]+(?:\.\d+)?)',
  caseSensitive: false,
);
final _account = RegExp(
  r'(?:a/c|acct|account|card)(?:\s*no\.?)?\s*(?:ending(?:\s*with)?\s*)?'
  r'[x*]*(\d{3,6})(?!\d)',
  caseSensitive: false,
);
final _vpa = RegExp(
  r'\b(?:vpa|upi\s*id)\s*:?\s*([\w.-]+@[a-z][a-z0-9]*)',
  caseSensitive: false,
);
final _payees = [
  // A dot ends the payee unless it sits inside a token holding an `@` (a UPI
  // id such as `ravi.k@okaxis`), which stays whole and is then skipped.
  RegExp(
    r'\bto\s+(.+?)(?=[,(;]|\.(?!\S*@)(?<!@\S*)| on | ref| upi|\n|$)',
    caseSensitive: false,
  ),
  RegExp(r'\bat\s+(.+?)(?= on |[.(\n])', caseSensitive: false),
  RegExp(r'\bfrom\s+(.+?)(?= via | on |[;(\n])', caseSensitive: false),
];
final _reference = RegExp(
  r'(?:upi\s*ref(?:\s*no)?|ref(?:erence)?(?:\s*(?:no|id))?|utr|rrn)'
  r'[:.\s]*([A-Za-z0-9]{6,})',
  caseSensitive: false,
);

/// Text naming the user's own account or card: never a payee.
final _ownAccount = RegExp(
  r'^your\b|\b(?:a/c|acct|account|card)\b|(?:^|\s)[x*]+\d{3,}',
  caseSensitive: false,
);
final _upi = RegExp('upi', caseSensitive: false);
final _card = RegExp('card', caseSensitive: false);

/// Whether [text] names an account or card ending. A bare number of 7 or more
/// digits (a consumer or policy number) is not one; a masked one (`XX1234`) is.
bool hasAccountMask(String text) => _account.hasMatch(text);

/// A best-effort reading of a bank SMS no template fits: the first amount that
/// is not the balance, the direction from the wording (unknown if it names
/// both or neither), and the account, payee and reference if present. Null
/// when there is no amount or it fails the #88 limits. The caller has already
/// ruled out promo, reminder and not-completed text.
TransactionFacts? readGeneric(
  String text, {
  required String bank,
  required DateTime receivedAt,
}) {
  final amount = _firstAmount(text);
  if (amount == null || !amountInRange(amount)) return null;
  final account = _account.firstMatch(text)?.group(1);
  final direction = verbDirection(text) ?? Direction.unknown;
  return TransactionFacts(
    amount: amount,
    direction: direction,
    occurredAt: receivedAt,
    bank: bank,
    method: _upi.hasMatch(text)
        ? PaymentMethod.upi
        : _card.hasMatch(text)
        ? PaymentMethod.card
        : PaymentMethod.other,
    accountLast4: account == null || account.length <= 4
        ? account
        : account.substring(account.length - 4),
    counterparty: _payee(text),
    upiId: _upiId(text),
    reference: _reference.firstMatch(text)?.group(1),
    creditHint: creditHintOf(text, direction),
  );
}

/// The first amount that does not start inside the balance phrase.
Paise? _firstAmount(String text) {
  final balance = balanceMatchIn(text);
  for (final m in _currency.allMatches(text)) {
    final inBalance =
        balance != null && m.start >= balance.start && m.start < balance.end;
    if (!inBalance) return Paise.tryParseRupees(m.group(1)!);
  }
  return null;
}

UpiId? _upiId(String text) {
  final raw = _vpa.firstMatch(text)?.group(1);
  return raw == null ? null : UpiId.tryParse(raw);
}

CounterpartyName? _payee(String text) {
  for (final pattern in _payees) {
    final raw = pattern.firstMatch(text)?.group(1);
    if (raw == null) continue;
    // A UPI id is kept in its own field, never as the payee's name.
    if (_ownAccount.hasMatch(raw.trim()) || raw.contains('@')) continue;
    final name = CounterpartyName.tryFrom(raw);
    if (name != null) return name;
  }
  return null;
}
