import 'package:drift/drift.dart';

// Table definitions are read by drift_dev at build time and never run.
@TableIndex(name: 'source_events_inbox_id', columns: {#inboxId})
@TableIndex(name: 'source_events_fingerprint', columns: {#fingerprint})
@TableIndex(name: 'source_events_reference', columns: {#reference})
@TableIndex(
  name: 'source_events_channel_external',
  columns: {#channel, #externalId},
  unique: true,
)
class SourceEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sender => text()();
  IntColumn get inboxId => integer().nullable()();
  TextColumn get fingerprint => text()();
  DateTimeColumn get receivedAt => dateTime()();

  /// `parsed`, `rejected` or `unknown`.
  TextColumn get outcome => text()();
  TextColumn get reason => text().nullable()();
  IntColumn get bundleVersion => integer().nullable()();
  TextColumn get templateId => text().nullable()();
  IntColumn get templateRev => integer().nullable()();

  IntColumn get amountPaise => integer().nullable()();
  TextColumn get direction => text().nullable()();
  DateTimeColumn get occurredAt => dateTime().nullable()();
  TextColumn get bank => text().nullable()();
  TextColumn get accountLast4 => text().nullable()();
  TextColumn get counterparty => text().nullable()();
  TextColumn get upiId => text().nullable()();
  TextColumn get reference => text().nullable()();
  TextColumn get method => text().nullable()();

  /// `Channel.name`: where the message came from.
  TextColumn get channel => text().withDefault(const Constant('sms'))();

  /// The Gmail message id or notification key; null for SMS.
  TextColumn get externalId => text().nullable()();

  /// The available balance the message quoted for its account, in paise.
  IntColumn get balancePaise => integer().nullable()();
}

@DataClassName('TxnRow')
@TableIndex(name: 'transactions_occurred_at', columns: {#occurredAt})
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get amountPaise => integer()();
  TextColumn get direction => text()();
  TextColumn get ledgerClass => text()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get bank => text()();
  TextColumn get accountLast4 => text().nullable()();
  TextColumn get counterparty => text().nullable()();
  TextColumn get upiId => text().nullable()();
  TextColumn get reference => text().nullable()();
  TextColumn get method => text()();

  /// `CreditHint.name` of a credit whose wording names what it is.
  TextColumn get creditHint => text().nullable()();
}

class TxnEvents extends Table {
  IntColumn get txnId => integer()();
  IntColumn get eventId => integer()();

  @override
  Set<Column<Object>> get primaryKey => {txnId, eventId};
}

/// Counts are times seen: a re-scan of the same message counts again.
class IngestStats extends Table {
  /// `NonFinancialKind.name`.
  TextColumn get kind => text()();
  IntColumn get count => integer()();

  @override
  Set<Column<Object>> get primaryKey => {kind};
}

/// Named integer cursors, e.g. how far the SMS history import has reached.
class Cursors extends Table {
  TextColumn get name => text()();
  IntColumn get value => integer()();

  @override
  Set<Column<Object>> get primaryKey => {name};
}

/// One monthly limit in paise. [category] is '' for the overall limit.
@DataClassName('BudgetRow')
class Budgets extends Table {
  TextColumn get category => text()();
  IntColumn get monthlyPaise => integer()();

  @override
  Set<Column<Object>> get primaryKey => {category};
}

/// User correction rules, authoritative over any classification.
/// [pattern] is a lower-cased UPI id or payee name.
@DataClassName('RuleRow')
class CategoryRules extends Table {
  TextColumn get pattern => text()();
  TextColumn get category => text()();

  /// `you` for a rule the user made.
  TextColumn get source => text()();

  /// The subcategory of [category]; null: none.
  TextColumn get subcategory => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {pattern};
}

/// The classifier's verdict per transaction. [ledgerClass] is
/// `LedgerClass.name`; [categorySource] says who chose [category].
@DataClassName('ClassRow')
class TxnClassification extends Table {
  IntColumn get txnId => integer()();
  TextColumn get ledgerClass => text()();
  TextColumn get category => text()();
  TextColumn get categorySource => text()();
  TextColumn get merchantId => text().nullable()();
  TextColumn get patternId => text().nullable()();
  TextColumn get transferKind => text().nullable()();
  IntColumn get linkedTxnId => integer().nullable()();
  BoolColumn get unsure => boolean()();

  /// The linked-payment group the row belongs to, while it is suggested or
  /// clubbed.
  IntColumn get groupId => integer().nullable()();

  /// `anchor` or `member`, only once the group is clubbed.
  TextColumn get groupRole => text().nullable()();

  /// The net of a clubbed group, on its anchor row. Null: the row's own
  /// amount counts.
  IntColumn get effectiveAmountPaise => integer().nullable()();

  /// `Direction.name` of the net; null: the row's own direction.
  TextColumn get effectiveDirection => text().nullable()();

  /// The subcategory of [category]; null: none.
  TextColumn get subcategory => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {txnId};
}

/// What the user decided about one transaction. [kind] is `category`,
/// `transfer`, `looksRight`, or `note` (the text on a hand-added entry).
@DataClassName('DecisionRow')
class UserDecisions extends Table {
  IntColumn get txnId => integer()();
  TextColumn get kind => text()();
  TextColumn get value => text()();
  DateTimeColumn get decidedAt => dateTime()();

  /// On a `category` decision, the subcategory of [value]; null: none.
  TextColumn get subcategory => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {txnId, kind};
}

/// A recurring pattern the engine noticed, with the user's answer.
@DataClassName('PatternRow')
class PatternCandidates extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get ruleJson => text().nullable()();
  TextColumn get category => text().nullable()();
  TextColumn get status => text()();
  IntColumn get evidence => integer()();
  TextColumn get factsJson => text()();
  DateTimeColumn get dismissedAt => dateTime().nullable()();
  IntColumn get dismissedEvidence => integer().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One QR the user scanned before paying. Stays on the phone. [matchedTxnId]
/// is the debit it was matched to; only `classifyAll` writes it.
@DataClassName('ScanRow')
class ScanIntents extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// The payee's UPI ID.
  TextColumn get pa => text()();
  TextColumn get pn => text().nullable()();
  TextColumn get mc => text().nullable()();
  IntColumn get amountPaise => integer().nullable()();
  DateTimeColumn get scannedAt => dateTime()();
  IntColumn get matchedTxnId => integer().nullable()();
}

/// A savings tip the user marked "Not for me". [id] is `kind:subject`; the
/// tip never comes back.
@DataClassName('TipDismissalRow')
class TipDismissals extends Table {
  TextColumn get id => text()();
  DateTimeColumn get dismissedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A category question the user pushed to the back with "Later". [key] is the
/// question key (`CategoryQuestion.key`).
@DataClassName('QuestionSnoozeRow')
class QuestionSnoozes extends Table {
  TextColumn get key => text()();
  DateTimeColumn get snoozedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// What the payment alerts know about one payment. [notifiedAt] is when its
/// notification was posted, [clearedAt] when it was cancelled; [handledAt] and
/// [handledHow] (`HandledHow.name`) say the user dealt with it; [snoozedAt] is
/// "Later". Keyed by the payment id; it holds no payment text.
@DataClassName('PaymentPromptRow')
class PaymentPrompts extends Table {
  IntColumn get txnId => integer()();
  DateTimeColumn get notifiedAt => dateTime().nullable()();
  DateTimeColumn get clearedAt => dateTime().nullable()();
  DateTimeColumn get handledAt => dateTime().nullable()();
  TextColumn get handledHow => text().nullable()();
  DateTimeColumn get snoozedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {txnId};
}

/// A gap between two consecutive balances of one account that the user said
/// is not missing money. Keyed by the two events that bound it; it holds no
/// message text.
@DataClassName('BalanceGapDismissalRow')
class BalanceGapDismissals extends Table {
  TextColumn get bank => text()();
  TextColumn get accountLast4 => text()();
  IntColumn get fromEventId => integer()();
  IntColumn get toEventId => integer()();

  @override
  Set<Column<Object>> get primaryKey => {fromEventId, toEventId};
}

/// A bank sender address the user added for email. [bankId] is the bundled
/// bank it belongs to, or null when it is just a sender.
@DataClassName('EmailSenderRow')
class EmailSenders extends Table {
  TextColumn get address => text()();
  TextColumn get bankId => text().nullable()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {address};
}

/// A set of payments with one counterparty the user may club into one.
/// [memberKey] is the sorted member ids joined by commas; [status] is
/// `suggested`, `clubbed` or `separate`. Only `classifyAll` creates a row;
/// only the user's choice changes [status].
@DataClassName('GroupRow')
@TableIndex(name: 'txn_groups_member_key', columns: {#memberKey}, unique: true)
class TxnGroups extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get memberKey => text()();
  TextColumn get status => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get decidedAt => dateTime().nullable()();
}

/// The transactions of one group.
class TxnGroupMembers extends Table {
  IntColumn get groupId => integer()();
  IntColumn get txnId => integer()();

  @override
  Set<Column<Object>> get primaryKey => {groupId, txnId};
}

/// A category the user made. [id] is `custom:<uuid>`; [icon] is a key the app
/// maps to an icon and [colorIndex] a slot of the app's category palette. It
/// stays on the phone and is never shared.
@DataClassName('CustomCategoryRow')
class CustomCategories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text()();
  IntColumn get colorIndex => integer()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Gmail message ids read as not a payment (not a bank sender, a promo, a
/// statement), so a rerun does not fetch them again. The id only: no text, no
/// sender, nothing else of the mail is kept. [bundleVersion] is the parser
/// bundle that read it: a newer bundle reads the mail again.
@DataClassName('SeenEmailRow')
class SeenEmails extends Table {
  TextColumn get messageId => text()();
  IntColumn get bundleVersion => integer()();

  @override
  Set<Column<Object>> get primaryKey => {messageId};
}

/// A subcategory the user made under the spending category [category]. [id] is
/// `custom:<uuid>`. It stays on the phone and is never shared.
@DataClassName('CustomSubcategoryRow')
class CustomSubcategories extends Table {
  TextColumn get id => text()();
  TextColumn get category => text()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A budget the user built from categories and payees, for a week (from
/// Monday), a month or fixed dates. [firstDay] and [lastDay] are IST days
/// (`2026-12-31`), set only for `dates`. [categories] and [payees] are JSON
/// lists; a payee is its `payeeKeyOf`.
@DataClassName('CustomBudgetRow')
class CustomBudgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get amountPaise => integer()();

  /// `BudgetPeriod.name`.
  TextColumn get period => text()();
  TextColumn get firstDay => text().nullable()();
  TextColumn get lastDay => text().nullable()();
  TextColumn get categories => text()();
  TextColumn get payees => text()();
  DateTimeColumn get createdAt => dateTime()();
}
