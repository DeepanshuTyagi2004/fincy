import '../domain/counterparty.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import 'bundle.dart';
import 'credit_hint.dart';
import 'safety.dart';

/// Template id stamped on facts read by [readGeneric]. The reading is a
/// best guess, so consumers treat it as unsure (#85).
const genericTemplateId = 'generic';

/// Template id of a generic reading of a bare "payment successful" text: no
/// account and no reference. Ingest may join it to the bank's own alert for
/// the same amount (see `_genericTwin`).
const genericConfirmationTemplateId = 'generic.confirmation';

/// The stamp of a generic reading that names a debit card and its ending. The
/// method only says "card", and the text is not kept.
const genericDebitCardTemplateId = 'generic.debit_card';

/// The stamp of a generic reading of a credit-card bill receipt: it moves the
/// user's own money, so it is a transfer and never income (#70).
const genericCardPaymentTemplateId = 'generic.card_payment';

final _cardBillReceipt = RegExp(
  // "credited to your ... Card XX1234"
  r'\b(?:received|credited)\b[^\n]{0,60}?\byour\s+(?:(?!debit\b)[\w-]+\s+){0,4}?'
  r'(?:credit\s+card\b|card\s*(?:ending\b|(?:no\.?\s*)?[x*]+\d))'
  // "towards your Credit Card XX1234 has been received"
  r'|\btowards\s+your\s+(?:(?!debit\b)[\w-]+\s+){0,4}?credit\s+card\b'
  r'[^\n]{0,60}?\b(?:received|credited)\b',
  caseSensitive: false,
);
final _payment = RegExp(r'\b(?:re)?payment\b', caseSensitive: false);
final _moneyBack = RegExp(
  r'\b(?:refund(?:ed)?|revers(?:ed|al)|cash\s?back)\b',
  caseSensitive: false,
);

/// Whether [text], read as a credit, says a payment reached the user's card. A
/// refund, reversal or cashback on the card is not one.
bool isCardBillReceipt(String text) =>
    _payment.hasMatch(text) &&
    _cardBillReceipt.hasMatch(text) &&
    !_moneyBack.hasMatch(text);

/// Whether [text] names a debit card with its ending. The ending keeps out a
/// footer such as "to block your debit card, call".
bool namesDebitCard(String text) => _debitCard.hasMatch(text);

final _debitCard = RegExp(
  r'\bdebit card\s*(?:no\.?\s*)?(?:ending(?:\s+with)?\s*)?[x*]*\d{3}',
  caseSensitive: false,
);

/// Stamps that show a payment left a bank account by its debit card. Any
/// other card payment may be a credit card's.
const debitCardTemplateIds = {
  genericDebitCardTemplateId,
  'hdfc_card_spent_debit',
  'hdfc_email_atm',
  'indusind_email_atm',
  'sbi_email_debit_card',
};

/// The stamps of generic readings.
const genericTemplateIds = {
  genericTemplateId,
  genericDebitCardTemplateId,
  genericCardPaymentTemplateId,
  genericConfirmationTemplateId,
};

/// Whether [templateId] marks a generic reading.
bool isGenericTemplateId(String? templateId) =>
    genericTemplateIds.contains(templateId);

/// Whether a generic reading is clear enough to count without the user
/// (#166): one direction, the user's own account or card ending, and a payee
/// or a reference. A credit whose wording names it ([creditHint]: interest,
/// refund, salary, cashback, dividend) needs no payee: the bank itself is the
/// payer. Anything less clear waits in review.
///
/// A payment-app notification ([fromPaymentApp]) carries no account ending:
/// the listed app stands in for the account, so that requirement is dropped.
bool genericCountsAlone({
  required Direction direction,
  required String? accountLast4,
  required String? counterparty,
  required String? upiId,
  required String? reference,
  String? creditHint,
  bool fromPaymentApp = false,
}) =>
    direction != Direction.unknown &&
    (fromPaymentApp || accountLast4 != null) &&
    (counterparty != null ||
        upiId != null ||
        reference != null ||
        creditHint != null);

final _currency = RegExp(
  // A comma counts only between digits: "Rs 500, Info" is 500.
  r'(?:\b(?:rs\.?|inr)|₹)\s*:?\s*(\d(?:[\d,]*\d)?(?:\.\d+)?)',
  caseSensitive: false,
);

/// A listed bank's amount with no currency: "debited by 250.0". The decimals
/// keep a date or a count ("debited by 04Dec26") out.
final _bareAmount = RegExp(
  r'\b(?:debited|credited)\s+(?:by|with|for)\s+(\d[\d,]*\.\d{1,2})'
  r'(?![\w/:.-])',
  caseSensitive: false,
);
final _account = RegExp(
  // "Ac" (PNB) only before a mask, so "AC" in a name is not an account.
  r'(?:a/c|acct|account|card|\bac(?=\s*[x*]))(?:\s*no\.?)?\s*(?:bill\s+)?(?:ending(?:\s*with)?\s*)?'
  r'[x*]*\s?(\d{3,6})(?!\d)',
  caseSensitive: false,
);
// "from your VPA x@y" is the user's own id, not the payee's.
final _vpa = RegExp(
  r'(?<!\byour\s{1,3})\b(?:vpa|upi\s*id)\s*:?\s*([\w.-]+@[a-z][a-z0-9]*)',
  caseSensitive: false,
);
final _payees = [
  // "NEFT Cr-IFSC0000001-PAYER-BENEFICIARY-REF": the payer is the first name.
  RegExp(
    r'\b(?:neft|imps|rtgs)\s*(?:cr|dr)?-[a-z0-9]+-(.+?)-',
    caseSensitive: false,
  ),
  // "for UPI-NAME-ref" and "Info: UPI/CR/123456/NAME" (or plain "Info: NAME").
  RegExp(r'\bfor\s+upi-(.+?)(?=-|\n|$)', caseSensitive: false),
  RegExp(
    r'\binfo[:-]\s*(?:upi/[a-z0-9]+/\d+/)?(.+?)(?=[.;/\n]|$)',
    caseSensitive: false,
  ),
  // A dot ends the payee unless it sits inside a token holding an `@` (a UPI
  // id such as `ravi.k@okaxis`), which stays whole and is then skipped.
  RegExp(
    r'\bto\s+(.+?)(?=[,(;]|\.(?!\S*@)(?<!@\S*)(?<!\b(?:dr|mr|mrs|ms)\.)| on | ref| upi| from | via |\n|$)',
    caseSensitive: false,
  ),
  // A dot inside a web address ("at axisbank.com") does not end the name.
  RegExp(
    r'\bat\s+(.+?)(?= on |[(\n]|\.(?!(?:com|in|net|org|co)\b))',
    caseSensitive: false,
  ),
  RegExp(
    r'\bfrom\s+(.+?)(?= via | on | ref|[;(,\n]'
    r'|(?<!\b(?:dr|mr|mrs|ms))\.(?:\s|$)|$)',
    caseSensitive: false,
  ),
  RegExp(
    r'\btowards\s+(.+?)(?= on | ref| via |[,;.(\n]|$)',
    caseSensitive: false,
  ),
  RegExp(
    r'\bby\s+(.+?)(?= on | ref| (?:neft|imps|rtgs|upi)\b|[,;.(\n]|$)',
    caseSensitive: false,
  ),
];

/// The value holds a digit: without that, "Reference number 6345..." would
/// give "erence" or "number", and every such payment would share it.
final _reference = RegExp(
  r'(?:ref(?:erence)?|utr|rrn)(?:\s*(?:num(?:ber)?(?![a-z])|no|id(?![a-z])))?(?:\s+is\b)?'
  r'[:.\s-]*((?=[A-Za-z]*\d)[A-Za-z0-9]{6,})',
  caseSensitive: false,
);

/// A 12-digit UPI or IMPS reference with no "ref" label: "UPI:634512345678",
/// "UPI/634512345678", "UPI/P2A/634512345678/RAVI".
final _railReference = RegExp(
  r'\b(?:upi|imps)[:/](?:[a-z0-9]{2,4}/)?(\d{12})\b',
  caseSensitive: false,
);

/// Text naming the user's own account or card: never a payee.
final _ownAccount = RegExp(
  r'^your\b|\b(?:a/c|acct|account|card)\b|(?:^|\s)[x*]+\d{3,}',
  caseSensitive: false,
);

/// A payment channel, not a name ("credited by UPI").
final _channelWord = RegExp(
  r'^(?:upi|neft|imps|rtgs|atm|nach|ecs|cheque|chq|cash|transfer|trf|mob'
  r'|mobile|net ?banking|internet|clearing)\b',
  caseSensitive: false,
);

/// An amount inside a would-be payee ("transfer of Rs 500", "by Rs."): not
/// a name.
final _amountInName = RegExp(
  r'^(?:rs|inr)\b|(?:rs\.?|inr|₹)\s*:?\s*\d',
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
/// ruled out promo, reminder and not-completed text. With [bareAmount] (a
/// listed bank's SMS) an amount with no currency after "debited by" counts.
TransactionFacts? readGeneric(
  String text, {
  required ParserBundle bundle,
  required String bank,
  required DateTime receivedAt,
  bool bareAmount = false,
}) {
  final bare = bareAmount ? _bareAmount.firstMatch(text)?.group(1) : null;
  final amount =
      _firstAmount(text) ?? (bare == null ? null : Paise.tryParseRupees(bare));
  if (amount == null || !amountInRange(amount)) return null;
  final direction = verbDirection(text, bundle) ?? Direction.unknown;
  return TransactionFacts(
    amount: amount,
    direction: direction,
    occurredAt: receivedAt,
    bank: bank,
    // A bill receipt is a card credit however it was paid: the transfer
    // pairing looks for those (`classify_new.dart`).
    method: direction == Direction.credit && isCardBillReceipt(text)
        ? PaymentMethod.card
        : _upi.hasMatch(text)
        ? PaymentMethod.upi
        : _card.hasMatch(text)
        ? PaymentMethod.card
        : PaymentMethod.other,
    accountLast4: accountLast4In(text),
    counterparty: payeeIn(text),
    upiId: _upiId(text),
    reference: referenceIn(text),
    creditHint: creditHintOf(text, direction),
  );
}

/// Whether [text] quotes an amount other than the balance.
bool hasTransactionAmount(String text) => _transactionAmount(text) != null;

/// Whether every amount in [text] is the balance (a balance notice).
bool balanceIsOnlyAmount(String text) =>
    _currency.hasMatch(text) && !hasTransactionAmount(text);

/// The first amount that does not start inside the balance phrase.
Paise? _firstAmount(String text) {
  final m = _transactionAmount(text);
  return m == null ? null : Paise.tryParseRupees(m.group(1)!);
}

/// A limit, a bill total or an outstanding sum quoted next to a payment: never
/// the payment's own amount. Between "limit" and its amount a card ending or a
/// date may stand, but no money verb: in "Overdraft Limit A/c XX1234 is debited
/// by Rs 500" the amount is the payment.
final _notThePayment = RegExp(
  r'(?:(?:(?:\bavl\.?\s*|\b)(?:lmt|limit)|\bavailable credit)\b'
  r'(?:(?!\b(?:debit(?:ed)?|credited|deducted|charged|spent|used|withdrawn'
  r'|withdrawal|paid|purchase|transfer(?:red)?|sent|received|deposited)\b)'
  r'(?:[^\d,;.\n]|[x*]\d{3,6}|\d{1,2}[-/ ][a-z\d]{2,3}[-/ ]\d{2,4})){0,40}?'
  r'|(?:total|min(?:imum)?)\.?\s*(?:amt\.?|amount)?\s*due|outstanding)'
  r'[:\s-]*(?:is\s*)?(?:rs\.?|inr|₹)\s*:?\s*[\d,]+(?:\.\d+)?',
  caseSensitive: false,
);

RegExpMatch? _transactionAmount(String text) {
  final skipped = [?balanceMatchIn(text), ..._notThePayment.allMatches(text)];
  for (final m in _currency.allMatches(text)) {
    if (!skipped.any((s) => m.start >= s.start && m.start < s.end)) return m;
  }
  return null;
}

UpiId? _upiId(String text) {
  final raw = _vpa.firstMatch(text)?.group(1);
  return raw == null ? null : UpiId.tryParse(raw);
}

/// Text that is not a name: a time ("10:10:10 IST"), a web address, an
/// account mask glued to "A/c" ("A/cX1234"), a footer ("To talk to us, drop
/// an email"), a date ("08-Dec-26").
final _notAName = RegExp(
  r'^\d{1,2}:\d{2}|\.(?:com|in|net|org)\b|^www\.|^a/?c(?=\s*[x*\d])'
  r'|^talk\s+to\b|^\d{1,2}[-/ ](?:[a-z]{3,9}|\d{1,2})[-/ ,]+\d{2,4}\b',
  caseSensitive: false,
);
final _letterWord = RegExp('[a-z]{2,}');

/// Words that carry no name ("if not done by you", "To dispute, call").
const _fillerWords = {
  'you',
  'your',
  'ur',
  'us',
  'dispute',
  'call',
  'sms',
  'ist',
  'hrs',
  'not',
  'done',
  'if',
  'the',
  'to',
  'of',
  'for',
  'by',
  'on',
  'at',
  'in',
  'is',
  'dear',
  'customer',
  'rs',
  'inr',
  'ref',
  'no',
  'block',
  'helpline',
};

/// Whether [raw] can be a payee's name: not a time, address or mask, and
/// it holds a word of two letters or more that is not filler.
bool _looksLikeName(String raw) {
  final text = raw.trim().toLowerCase();
  return !_notAName.hasMatch(text) &&
      _letterWord.allMatches(text).any((m) => !_fillerWords.contains(m[0]));
}

/// The account or card ending named in [text] (its last four digits), or null.
String? accountLast4In(String text) {
  final account = _account.firstMatch(text)?.group(1);
  return account == null || account.length <= 4
      ? account
      : account.substring(account.length - 4);
}

/// The bank reference (UTR, RRN, UPI ref) named in [text], or null.
String? referenceIn(String text) =>
    _reference.firstMatch(text)?.group(1) ??
    _railReference.firstMatch(text)?.group(1);

/// The payee named in [text] by the first pattern that yields a real name.
CounterpartyName? payeeIn(String text) {
  for (final pattern in _payees) {
    final name = payeeNameFrom(pattern.firstMatch(text)?.group(1));
    if (name != null) return name;
  }
  return null;
}

/// [raw] as a payee name, or null when it is not one: the user's own account,
/// a channel word, an amount, a UPI id or text with no real word.
CounterpartyName? payeeNameFrom(String? raw) {
  if (raw == null) return null;
  // A UPI id is kept in its own field, never as the payee's name.
  if (_ownAccount.hasMatch(raw.trim()) ||
      _channelWord.hasMatch(raw.trim()) ||
      _amountInName.hasMatch(raw.trim()) ||
      !_looksLikeName(raw) ||
      raw.contains('@')) {
    return null;
  }
  return CounterpartyName.tryFrom(raw);
}
