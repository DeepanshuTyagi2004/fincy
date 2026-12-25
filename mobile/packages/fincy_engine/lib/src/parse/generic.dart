import '../domain/counterparty.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import 'account_mentions.dart';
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
  genericCashDebitCardTemplateId,
  'hdfc_card_spent_debit',
  'hdfc_email_atm',
  'indusind_email_atm',
  'sbi_email_debit_card',
};

/// The stamps of a generic reading of completed cash from a machine: it has no
/// payee to name, so it counts without one.
const genericCashTemplateId = 'generic.cash';
const genericCashDebitCardTemplateId = 'generic.cash_debit_card';

/// Whether [templateId] marks a reading of cash taken from a machine.
bool isCashTemplateId(String? templateId) =>
    templateId == genericCashTemplateId ||
    templateId == genericCashDebitCardTemplateId ||
    templateId == 'hdfc_email_atm' ||
    templateId == 'axis_email_atm' ||
    templateId == 'indusind_email_atm';

/// The stamps of generic readings.
const genericTemplateIds = {
  genericCashTemplateId,
  genericCashDebitCardTemplateId,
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
/// payer, and cash from a machine ([cashWithdrawal]) has none. Anything less
/// clear waits in review.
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
  bool cashWithdrawal = false,
}) =>
    direction != Direction.unknown &&
    (fromPaymentApp || accountLast4 != null) &&
    (counterparty != null ||
        upiId != null ||
        reference != null ||
        creditHint != null ||
        cashWithdrawal);

final _currency = RegExp(
  // A comma counts only between digits: "Rs 500, Info" is 500.
  r'(?:\b(?:rs\.?|inr)|₹)\s*:?\s*(\d(?:[\d,]*\d)?(?:\.\d+)?|\.\d{1,2}(?!\d))',
  caseSensitive: false,
);

/// A listed bank's amount with no currency: "debited by 250.0". The decimals
/// keep a date or a count ("debited by 04Dec26") out.
final _bareAmount = RegExp(
  r'\b(?:debited|credited)\s+(?:by|with|for)\s+(\d[\d,]*\.\d{1,2})'
  r'(?![\w/:.-])',
  caseSensitive: false,
);
// "from your VPA x@y" is the user's own id, not the payee's.
final _vpa = RegExp(
  r'(?<!\byour\s{1,3})\b(?:vpa|upi\s*id)\s*:?\s*([\w.-]+@[a-z][a-z0-9]*)',
  caseSensitive: false,
);
final _payees = [
  // "Info- NEFT/ref/NAME" (Axis), "towards NEFT/ref/NAME" (IndusInd).
  RegExp(
    r'\b(?:info|towards)[-:\s]+(?:neft|imps|rtgs)/[a-z0-9]+/([^/.\n]+)',
    caseSensitive: false,
  ),
  // "by NEFT NAME Avl Bal" (Union).
  RegExp(
    r'\bby (?:neft|imps|rtgs) (?!(?:ref|to|on|from|utr|rrn|txn|transfer)\b)'
    r'([a-z][^,\n]*?)(?=\s+(?:avl|ref|on)\b|[.,;(]|\n|$)',
    caseSensitive: false,
  ),
  // "Card X1234 @NAME 03-12-2026" (Yes).
  RegExp(
    r'\bcard\s+[x*]*\d+\s+@(?!upi_)\s*([a-z][^\n]*?)'
    r'(?=\s+on\b|\s+\d{1,2}[-/]|\.(?:\s|$)|\n|$)',
    caseSensitive: false,
  ),
  // The merchant on its own line, after the time (Axis card).
  RegExp(r'\bist\n\s*([^\n]+?)\s*\n\s*avl\b', caseSensitive: false),
  // "through NEFT with UTR X by NAME, INFO: ..." (SBI).
  RegExp(
    r'\bwith utr \S+ by\s+(.+?)(?=,\s|\s*-sbi\b|\.?\s*$|\n)',
    caseSensitive: false,
  ),
  // "processed the payment of INR 10 for NAME, as per the Standing ..."
  RegExp(
    r'\bpayment of (?:rs\.?|inr)\s*[\d,.]+ for\s+(.+?),\s*as per the standing\b',
    caseSensitive: false,
  ),
  // "Your txn of ₹10 at NAME on your ... card".
  RegExp(
    r'\btxn of (?:rs\.?|inr|₹)\s*[\d,.]+ at\s+(.+?)(?= on your )',
    caseSensitive: false,
  ),
  // "; NAME credited" (ICICI, IDFC), "Bal Rs 400 NAME credited" (IDBI).
  RegExp(r';\s*([^;\n]{2,40}?)\s+credited\b', caseSensitive: false),
  RegExp(
    r'\bbal\s+(?:rs\.?|inr)\s*[\d,]+(?:\.\d+)?\s+([a-z][^;\n]{1,40}?)\s+'
    r'credited\b',
    caseSensitive: false,
  ),
  // "for UPI-<ref>-NAME.", "at UPI-<ref>-NAME".
  RegExp(
    r'\bupi-\d{6,}-([^-\n]+?)(?=\.(?:\s|$)| on | avl |\n|$)',
    caseSensitive: false,
  ),
  // "UPI/DR/<ref>/NAME/", "UPI/TGRB/<ref>/NAME".
  RegExp(
    r'\b(?:upi|imps)/[a-z]{2,4}/[a-z]?\d{6,}/\s*([^/\n]+?)'
    r'(?=/| value | on \d|\s+\d{2}-\d{2}-\d{4}|\.(?:\s|$)|\n|$)',
    caseSensitive: false,
  ),
  // "Info NEFT-ref-NAME.", "--NEFT/ref/NAME (CLR BAL".
  RegExp(
    r'\binfo[:\s-]*(?:neft|imps|rtgs)-[a-z0-9]+-([^-\n]+?)'
    r'(?=\.(?:\s|$)|\n|$)',
    caseSensitive: false,
  ),
  RegExp(
    r'--(?:neft|imps|rtgs)/[a-z0-9]+/([^/(\n]+?)(?=\s*[(/\n])',
    caseSensitive: false,
  ),
  // "BIL*INFT*001928*RENT": the name follows the channel and the number.
  RegExp(r'bil\*(?:[a-z]+\*)?\d+\*\s*([^*.\n]+)', caseSensitive: false),
  RegExp(
    r'\b(?:info\s*(?:ach|nach|bil)|vin|ach)\*\s*([^*.\n]+)',
    caseSensitive: false,
  ),
  RegExp(
    r'\blinked to mobile \S+?\s*[-–]\s*([^(.\n]+?)(?=\s*\(|\.|\n|$)',
    caseSensitive: false,
  ),
  RegExp(r'\bfor\s+(?:imps|neft|rtgs)\s+-([^-\n]+)-', caseSensitive: false),
  // "NAME has received Rs 21 from your A/c".
  RegExp(
    r'(?:^|[,:]\s*)([^\n.,:]{3,60}?) has received (?:rs|inr)',
    caseSensitive: false,
  ),
  RegExp(
    r'\bfrom account [x*\d]+/([^(\n]+?)\s*(?=\(|\n|$)',
    caseSensitive: false,
  ),
  RegExp(
    r'\bdebit:rs\.?\s*[\d,.]+\s+([a-z][^\n]*?)\s+bal:',
    caseSensitive: false,
  ),
  RegExp(r'\bused at\s+(.+?)\s+for (?:rs|inr)', caseSensitive: false),
  RegExp(r'\bregistered against (.+?) for (?:rs|inr)', caseSensitive: false),
  RegExp(r'@upi_(.+?)(?=\s+\d{2}-\d{2}-\d{4}|\.|\n|$)', caseSensitive: false),
  RegExp(r'\bspent@\s*(.+?)(?= on \d|\.|\n|$)', caseSensitive: false),
  RegExp(
    r'\bby\s+mb\s+(?:ref(?:\s*no)?\s+)?\d+\s+([a-z][^,\n]*?)(?=,)',
    caseSensitive: false,
  ),
  // "of NAME" after another bank's account: "from BANK A/c ***0001 of NAME".
  RegExp(
    r'\bfrom\s+\w+\s+a/c\s+\S+\s+of\s+(.+?)(?=\s*\.| on |\n|$)',
    caseSensitive: false,
  ),
  // "on 02-Dec-26 on NAME. Avl Limit", "... at NAME. Avl Lmt".
  RegExp(
    r'\bon\s+\d{1,2}-[a-z]{3}-\d{2,4}\s+(?:on|at)\s+(.+?)'
    r'(?=\.?\s+(?:avl|avb)\b|\.?\s*$)',
    caseSensitive: false,
  ),
  // Initials keep their dots: "to M. K. STORES".
  RegExp(
    r'\bto\s+((?:[a-z]\.\s*){1,3}[a-z][a-z &]+?)(?=[.;,]| on | upi| ref|\n|$)',
    caseSensitive: false,
  ),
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
    // "Go to ... support" is an instruction, not a payee.
    r'(?<!\bgo )\bto\s+(.+?)(?=[,(;]|\.(?!\S*@)(?<!@\S*)(?<!\b(?:dr|mr|mrs|ms)\.)| on | ref| upi| from | via | and debited\b| for (?:[\w-]+ ){0,3}due\b|\n|$)',
    caseSensitive: false,
  ),
  // A dot inside a web address ("at axisbank.com") does not end the name.
  RegExp(
    r'\bat\s+(.+?)(?= on | ref |[(\n]|\.(?!(?:com|in|net|org|co)\b))',
    caseSensitive: false,
  ),
  RegExp(
    r'\bfrom\s+(?:beneficiary\s+)?(.+?)(?= via | on | ref| has been |/upi\b|[;(,\n]'
    r'|(?<!\b(?:dr|mr|mrs|ms))\.(?:\s|$)|$)',
    caseSensitive: false,
  ),
  RegExp(
    r'\btowards\s+(.+?)(?= on | ref| via |[,;.(\n]|$)',
    caseSensitive: false,
  ),
  RegExp(
    r'\bby\s+(.+?)(?= on | ref| thru | (?:neft|imps|rtgs|upi)\b|[,;.(\n]|$)',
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
  r'|mobile|mb|net ?banking|internet|clearing)\b',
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
bool hasAccountMask(String text) => accountPattern.hasMatch(text);

/// A best-effort reading of a bank SMS no template fits: the first amount that
/// is not the balance, the direction from the wording (unknown if it names
/// both or neither), and the account, payee and reference if present. Null
/// when there is no amount or it fails the #88 limits. The caller has already
/// ruled out promo, reminder and not-completed text. With [bareAmount] (a
/// listed bank's SMS) an amount with no currency after "debited by" counts.
/// [bankWords] are the sending bank's own ([BankInfo.words]).
TransactionFacts? readGeneric(
  String text, {
  required ParserBundle bundle,
  required String bank,
  required DateTime receivedAt,
  bool bareAmount = false,
  Set<String> bankWords = const {},
}) {
  final bare = bareAmount ? _bareAmount.firstMatch(text)?.group(1) : null;
  final amount =
      _firstAmount(text) ?? (bare == null ? null : Paise.tryParseRupees(bare));
  if (amount == null || !amountInRange(amount)) return null;
  final accounts = accountMentions(
    text,
    bankWords: bankWords,
    anyBank: bundle.bankWords,
  );
  final direction =
      verbDirection(text, bundle, bankWords, accounts) ?? Direction.unknown;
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
    accountLast4: _movedAccount(text, direction, accounts),
    counterparty: payeeIn(text),
    upiId: upiIdIn(text),
    reference: referenceIn(text),
    creditHint: creditHintOf(text, direction),
  );
}

/// Whether [text] quotes an amount other than the balance.
bool hasTransactionAmount(String text) => _transactionAmount(text) != null;

/// Whether every amount in [text] is the balance (a balance notice).
bool balanceIsOnlyAmount(String text) =>
    _currency.hasMatch(text) && !hasTransactionAmount(text);

/// "Rs 1.5 Lakh", "Rs 2 crore". Never "Cr": that is also a credit.
final _bigUnit = RegExp(
  r'\s*(?:(lakhs?|lacs?)|crores?)\b',
  caseSensitive: false,
);

/// The first amount that does not start inside the balance phrase.
Paise? _firstAmount(String text) {
  final m = _transactionAmount(text);
  if (m == null) return null;
  final amount = Paise.tryParseRupees(m.group(1)!);
  final unit = _bigUnit.matchAsPrefix(text, m.end);
  if (amount == null || unit == null) return amount;
  return Paise(amount.value * (unit.group(1) == null ? 10000000 : 100000));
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
  r'[:\s-]*(?:is\s*)?(?:rs\.?|inr|₹)\s*:?\s*[\d,]+(?:\.\d+)?'
  // The principal of a deposit that ended, when what was paid out follows.
  r'|\b(?:fd|rd|deposit)\b[^\n;]{0,40}?\bof\s+(?:rs\.?|inr|₹)\s*[\d,]+'
  r'(?:\.\d+)?(?=\s+(?:has\s+|is\s+|was\s+)?(?:been\s+)?(?:matured|closed)\b'
  r'[^\n]*?(?:rs\.?|inr|₹)\s*[\d,]+(?:\.\d+)?\s+'
  r'(?:has been |is |was )?credited\b)',
  caseSensitive: false,
);

/// "... autopay for Rs 15000 ... An initial amount of Rs 3 has been debited":
/// the payment is the initial amount, never the mandate's limit.
final _initialAmount = RegExp(
  r'\binitial amount of\s+(?=(?:rs\.?|inr|₹)\s*[\d,.]+\s+(?:has been|is|was) '
  r'debited)',
  caseSensitive: false,
);

RegExpMatch? _transactionAmount(String text) {
  final initial = _initialAmount.firstMatch(text);
  if (initial != null) {
    return _currency.allMatches(text, initial.end).firstOrNull;
  }
  final skipped = [?balanceMatchIn(text), ..._notThePayment.allMatches(text)];
  for (final m in _currency.allMatches(text)) {
    if (!skipped.any((s) => m.start >= s.start && m.start < s.end)) return m;
  }
  return null;
}

/// A UPI id with no "VPA" label: "to name@okaxis". The handle has no dot, so
/// an email address never matches.
final _bareVpa = RegExp(
  r'\b(?:to|from|linked to)\s+\**([\w.-]+@[a-z][a-z0-9]{1,})'
  r'(?![\w@-]|\.[a-z])',
  caseSensitive: false,
);

UpiId? upiIdIn(String text) {
  final raw =
      _vpa.firstMatch(text)?.group(1) ?? _bareVpa.firstMatch(text)?.group(1);
  return raw == null ? null : UpiId.tryParse(raw);
}

/// Text that is not a name: a time ("10:10:10 IST"), a web address, an
/// account mask glued to "A/c" ("A/cX1234"), a footer ("To talk to us, drop
/// an email"), a date ("08-Dec-26").
final _notAName = RegExp(
  r'^\d{1,2}:\d{2}|\.(?:com|in|net|org)\b(?!\s+(?:ltd|limited|pvt)\b)'
  r'|^www\.|^a/?c(?=\s*[x*\d])'
  r'|^talk\s+to\b|^\d{1,2}[-/ ](?:[a-z]{3,9}|\d{1,2})[-/ ,]+\d{2,4}\b'
  r'|^https?:|^error\b|^beneficiary\b|^report\b|^any\b|\bsubsequent\b'
  r'|^calling\b|\b(?:rs|inr)\.?$|^[a-z]+-\d{3,}$',
  caseSensitive: false,
);
final _letterWord = RegExp('[a-z]{2,}');

/// An instruction to the reader ("call 1800...", "manage your ..."), a batch
/// id, or a value ending in the bank's own signature ("you-Federal Bank"):
/// never a payee. A shop may open with the same word ("Call A Cab").
final _notAPayee = RegExp(
  r'^(?:you-|you$|call\s+(?:on\s+|us\b|\d)|contact\s+(?:us|customer|bank)\b'
  r'|support(?:@|\s+(?:on|at)\b)|manage\s+your\b'
  r'|explore\s+(?:more|possibility)\b|batchid\b)'
  r'|^emis?(?:\s+(?:at|for|in|of|with)\b|$)'
  r'|^(?:late|annual|service|penalty|penal)\s+(?:fee|charge)s?$'
  r'|-\s*(?:sbi|bob|pnb|iob|cboi|boi|(?:[a-z&]+\s){0,3}bank)\s*\.?$',
  caseSensitive: false,
);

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

/// The first account or card ending named in [text] (its last four digits), a
/// masked or short one before one written in full. Null when none is.
String? accountLast4In(String text) {
  final masked = accountPattern.firstMatch(text);
  final account =
      masked?[1] ?? masked?[2] ?? fullNumberPattern.firstMatch(text)?[1];
  return account == null || account.length <= 4
      ? account
      : account.substring(account.length - 4);
}

/// The ending a payment of [direction] is stored under: [accountLast4In],
/// unless the text puts that account on the other side of the payment (or it
/// is a loan, a bill or a payee) and says which account is on this one.
String? _movedAccount(
  String text,
  Direction direction,
  List<AccountMention> accounts,
) {
  final first = accountLast4In(text);
  if (direction == Direction.unknown) return first;
  final (mine, theirs) = direction == Direction.debit
      ? (MoneySide.out, MoneySide.into)
      : (MoneySide.into, MoneySide.out);
  final named = [
    for (final a in accounts)
      if (a.ending != null) a,
  ];
  final stored = named.where((a) => a.ending == first).firstOrNull;
  if (stored == null) return first;
  final notThisSide = stored.purpose
      ? stored.side != mine
      : stored.side == theirs && !stored.yours;
  if (!notThisSide) return first;
  for (final a in named) {
    if (!a.purpose &&
        !a.someones &&
        !a.named &&
        (a.side == mine || a.yours && a.side != theirs)) {
      return a.ending;
    }
  }
  return first;
}

/// The bank reference (UTR, RRN, UPI ref) named in [text], or null.
String? referenceIn(String text) =>
    _reference.firstMatch(text)?.group(1) ??
    _railReference.firstMatch(text)?.group(1);

final _cashWithdrawal = RegExp(
  r'\bwithdrawn\b[^\n]{0,200}?\batm\b|\batm\b[^\n]{0,200}?\bwithdrawn\b'
  r'|\bwithdrawn\b[\s\S]{0,60}?\b(?:debit card\b|bank card\s+x)'
  // Not "free cash withdrawals", or a limit or charges said to apply.
  r'|(?<!\b(?:free|cardless) )(?:(?:\b|\bnfs)cash\s*|\batm[\s*/-]*)'
  r'(?:wdl|withdrawal)\b(?!\s+(?:limit|facility'
  r'|(?:charges?|fees?)\s+(?:apply|applicable|applies|may|will)))'
  // "thru card XX9239 ... ATM" (PNB).
  r'|\b(?:thru|through)\s+(?:debit\s*)?card\s+[x*]*\d+[^\n]{0,60}?\batm\b'
  // "debited ... thru ATM", never "by ATM annual fee".
  r'|\bdebited\b[^\n]{0,80}?\b(?:thru|through|by) atm\b'
  r'(?!\s+(?:annual|card|fee|charge))'
  // SBI's "transaction number N for Rs.N by SBI Debit Card X at TERMINAL":
  // a machine's id, never a shop's name.
  r'|\btransaction number \d+ for (?:rs\.?|inr)\s*[\d,.]{1,15} by '
  r'(?:[a-z]+ )?debit card\b[^\n]{0,30}?\bat\s+(?=[a-z0-9]*\d{6})[a-z0-9]+\b',
  caseSensitive: false,
);

/// Whether [text] tells of cash taken from a machine. A purchase never does,
/// whatever its footer says of withdrawals.
bool isCashWithdrawal(String text) =>
    !_purchase.hasMatch(text) && _cashWithdrawal.hasMatch(text);

/// An amount spent, or a purchase named: never "you have spent 1".
final _purchase = RegExp(
  r'\bspent\s+(?:rs\.?|inr|₹|on\b|at\b|using\b|via\b)'
  r'|(?:\b(?:rs\.?|inr)|₹)\s*:?\s*[\d,.]{1,15}\s+(?:(?:has been|was|is)\s+)?'
  r'spent\b'
  r'|\bpurchase (?:of|at)\b',
  caseSensitive: false,
);

/// Whether [ending], the one cash in [text] is stored under, is a bank card's
/// and not the account's. "HDFC Bank Card x1190" is a debit card though the
/// message does not say so; a credit card is not one.
bool isBankCardEnding(String text, String ending) {
  final named = accountPattern
      .allMatches(text)
      .where((m) => (m[1] ?? m[2])!.endsWith(ending))
      .firstOrNull;
  return named != null &&
      named[0]!.toLowerCase().startsWith('card') &&
      (namesDebitCard(text) || !_creditCard.hasMatch(text));
}

final _creditCard = RegExp(r'\bcredit\s*card\b', caseSensitive: false);

final _paidYou = RegExp(
  r'\b(?:paid|sent) you (?:₹|rs\.?|inr)[ :]{0,3}\d[\d,]*(?:\.\d+)?',
  caseSensitive: false,
);

/// The "paid you ₹20" of [text] that holds the amount being read, or null. One
/// that quotes another amount tells of another payment.
RegExpMatch? paidYou(String text) {
  // Asked of every message: the amount is only looked for beside the words.
  if (!_paidYou.hasMatch(text)) return null;
  final amount = _transactionAmount(text);
  if (amount == null) return null;
  return _paidYou
      .allMatches(text)
      .where((m) => m.start <= amount.start && amount.start < m.end)
      .firstOrNull;
}

/// "NAME paid you", read just before [paidYou]. The gap is bounded: a long run
/// of blank lines must not be searched from every line.
final _payer = RegExp(
  r'(?:^|[,:\n][ \t\r]{0,3})([^\n.,:]{3,60}?) (?:has )?(?=(?:paid|sent) you )',
  caseSensitive: false,
);

/// The payee named in [text] by the first pattern that yields a real name.
CounterpartyName? payeeIn(String text) {
  // Cash from a machine has no payee.
  if (isCashWithdrawal(text)) return null;
  final toYou = paidYou(text);
  if (toYou != null) {
    final payer = _payer
        .allMatches(text)
        .where((m) => m.end == toYou.start)
        .firstOrNull;
    final name = payeeNameFrom(payer?.group(1));
    if (name != null) return name;
  }
  for (final pattern in _payees) {
    // "credited by Rs2000 on ... by NAME": the last pattern looks past an
    // amount to the next "by".
    final matches = pattern == _payees.last
        ? pattern.allMatches(text)
        : pattern.allMatches(text).take(1);
    for (final m in matches) {
      final name = payeeNameFrom(m.group(1));
      if (name != null) return name;
    }
  }
  return null;
}

/// [raw] as a payee name, or null when it is not one: the user's own account,
/// a channel word, an amount, a UPI id or text with no real word.
CounterpartyName? payeeNameFrom(String? raw) {
  if (raw == null) return null;
  // A UPI id is kept in its own field, never as the payee's name.
  if (_ownAccount.hasMatch(raw.trim()) ||
      _notAPayee.hasMatch(raw.trim()) ||
      _channelWord.hasMatch(raw.trim()) ||
      _amountInName.hasMatch(raw.trim()) ||
      !_looksLikeName(raw) ||
      raw.contains('@')) {
    return null;
  }
  return CounterpartyName.tryFrom(raw);
}
