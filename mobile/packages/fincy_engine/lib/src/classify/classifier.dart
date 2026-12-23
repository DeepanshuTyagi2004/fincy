import '../domain/money.dart';
import '../domain/transaction.dart';
import '../patterns/patterns.dart';
import 'income_words.dart';
import 'learned_words.dart';
import 'merchants.dart';
import 'shop_words.dart';
import 'transfers.dart';

/// Who chose a transaction's category, strongest first.
enum CategorySource {
  userTxn,
  userRule,
  transfer,
  scan,
  merchant,
  pattern,
  learned,
  keyword,
  none,
}

/// Category of a transfer row; it is out of spend, so this is only a label.
const transferCategory = 'personal_transfer';

const _otherCategory = 'other';
const _otherIncomeCategory = 'other_income';
const _istShift = Duration(hours: 5, minutes: 30);

/// A pattern the user confirmed, ready to match payments.
final class ConfirmedPattern {
  const ConfirmedPattern({
    required this.id,
    required this.kind,
    required this.rule,
    required this.category,
  });

  final String id;
  final PatternKind kind;
  final PatternRule rule;
  final String category;
}

/// Where a payment stands in a linked-payment group.
enum GroupRole { anchor, member }

/// A payment's membership of a group. [role], [amount] and [direction] are
/// set only once the group is clubbed; until then the payment counts as it
/// is and only carries the flag.
final class GroupMark {
  const GroupMark(this.id, {this.role, this.amount, this.direction});

  final int id;
  final GroupRole? role;

  /// The net, on the anchor only.
  final Paise? amount;

  /// The net's direction, on the anchor only; `unknown` for a zero net.
  final Direction? direction;
}

/// Everything the classifier knows about one transaction.
final class ClassInput {
  const ClassInput({
    required this.id,
    required this.amount,
    required this.direction,
    required this.ingestClass,
    required this.occurredAt,
    this.counterparty,
    this.upiId,
    this.userCategory,
    this.userSubcategory,
    this.userTransfer,
    this.excluded = false,
    this.mark,
    this.merchant,
    this.ruleCategory,
    this.ruleSubcategory,
    this.scanCategory,
    this.group,
    this.creditHint,
    this.typedIn = false,
  });

  final int id;
  final Paise amount;
  final Direction direction;

  /// The class the ingest step stored.
  final LedgerClass ingestClass;
  final DateTime occurredAt;
  final String? counterparty;
  final String? upiId;

  /// The user's category for this one payment.
  final String? userCategory;

  /// The subcategory the user gave with [userCategory].
  final String? userSubcategory;

  /// The user's transfer decision: true marks it, false undoes a detection.
  final bool? userTransfer;

  /// The user said this is not a payment: it stays out of every total, in
  /// review.
  final bool excluded;

  /// What [findTransfers] found.
  final TransferMark? mark;
  final Merchant? merchant;

  /// The category of the user's payee rule, if one matches.
  final String? ruleCategory;

  /// The subcategory of that rule.
  final String? ruleSubcategory;

  /// The category from the MCC of a scan that matched this payment.
  final String? scanCategory;

  /// The group this payment belongs to, if it is suggested or clubbed.
  final GroupMark? group;

  /// What the credit's own wording says it is, if it said.
  final CreditHint? creditHint;

  /// The user added this entry by hand.
  final bool typedIn;

  /// This input with [scanCategory] set.
  ClassInput withScanCategory(String? category) =>
      _copy(scanCategory: category);

  /// This input with [group] set.
  ClassInput withGroup(GroupMark? group) => _copy(group: group);

  ClassInput _copy({String? scanCategory, GroupMark? group}) => ClassInput(
    id: id,
    amount: amount,
    direction: direction,
    ingestClass: ingestClass,
    occurredAt: occurredAt,
    counterparty: counterparty,
    upiId: upiId,
    userCategory: userCategory,
    userSubcategory: userSubcategory,
    userTransfer: userTransfer,
    excluded: excluded,
    mark: mark,
    merchant: merchant,
    ruleCategory: ruleCategory,
    ruleSubcategory: ruleSubcategory,
    scanCategory: scanCategory ?? this.scanCategory,
    group: group ?? this.group,
    creditHint: creditHint,
    typedIn: typedIn,
  );
}

/// The verdict for one transaction.
final class ClassResult {
  const ClassResult({
    required this.ledgerClass,
    required this.category,
    required this.source,
    this.subcategory,
    this.merchantId,
    this.patternId,
    this.transferKind,
    this.linkedTxnId,
  });

  final LedgerClass ledgerClass;
  final String category;

  /// From whoever chose [category]; null: none.
  final String? subcategory;
  final CategorySource source;
  final String? merchantId;
  final String? patternId;
  final TransferKind? transferKind;
  final int? linkedTxnId;
}

/// Lower-cased UPI id, else lower-cased payee name, spaces collapsed.
String? payeeKeyOf({String? upiId, String? counterparty}) {
  final raw = upiId ?? counterparty;
  if (raw == null) return null;
  final key = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  return key.isEmpty ? null : key;
}

/// The transfer mark that applies after the user's decision, or null.
TransferMark? _effectiveMark(ClassInput i) {
  if (i.excluded) return null;
  final user = i.userTransfer;
  if (user != null) return user ? const TransferMark(TransferKind.user) : null;
  // A row the ingest step could not read stays in review.
  return i.ingestClass == LedgerClass.needsReview ? null : i.mark;
}

/// The class after the user's decisions, the detected marks and a clubbed
/// group. A row the user excluded is `needsReview` whatever else says. A
/// clubbed group's anchor takes the class of its net, and its other members
/// are `grouped`; so is the anchor of a group that nets to zero.
LedgerClass effectiveClass(ClassInput i) {
  if (i.excluded) return LedgerClass.needsReview;
  if (_effectiveMark(i) != null) return LedgerClass.transfer;
  final group = i.group;
  if (group?.role == GroupRole.member) return LedgerClass.grouped;
  if (group?.role == GroupRole.anchor) {
    return switch (group!.direction) {
      Direction.debit => LedgerClass.spend,
      Direction.credit => LedgerClass.income,
      _ => LedgerClass.grouped,
    };
  }
  return i.ingestClass;
}

/// A spend payment as the pattern detectors read it. Null unless [i] is
/// spend. [PatternTxn.atIst] is IST wall time, built as a non-UTC value.
PatternTxn? patternTxnOf(ClassInput i) {
  if (effectiveClass(i) != LedgerClass.spend) return null;
  final ist = i.occurredAt.toUtc().add(_istShift);
  return PatternTxn(
    id: i.id,
    paise: (i.group?.amount ?? i.amount).value,
    atIst: DateTime(
      ist.year,
      ist.month,
      ist.day,
      ist.hour,
      ist.minute,
      ist.second,
    ),
    p2p: i.merchant == null,
    payeeKey: payeeKeyOf(upiId: i.upiId, counterparty: i.counterparty),
    payeeName: i.counterparty ?? i.upiId,
    merchantId: i.merchant?.id,
    merchantCategory: i.merchant?.category,
  );
}

/// Classifies one transaction. Category precedence, highest first: the
/// user's category for this payment, the user's payee rule, transfer,
/// the category of a matching scan, merchant, a confirmed pattern (P2P spend
/// only), a learned word, a custom category's name word, a strong shop word,
/// `other`.
/// A credit takes only income categories: the user's choice or payee rule,
/// an income word in the payer's name, a payer or word learned from the user's
/// income choices, else
/// `other_income`. A key of the wrong direction is ignored at every level.
ClassResult classify(
  ClassInput i, {
  List<ConfirmedPattern> patterns = const [],
  Map<String, int> payeeCounts = const {},
  int newPayeeMaxSeen = 2,
  required ShopWords words,
  Map<String, String> learned = const {},
  Map<String, String> learnedIncome = const {},
  Map<String, String> learnedPayers = const {},
  Map<String, String> customNames = const {},
}) {
  final mark = _effectiveMark(i);
  final ledgerClass = effectiveClass(i);
  final merchant = i.merchant;
  ClassResult result(
    String category,
    CategorySource source, {
    String? id,
    String? sub,
  }) => ClassResult(
    ledgerClass: ledgerClass,
    category: category,
    subcategory: sub,
    source: source,
    merchantId: merchant?.id,
    patternId: id,
    transferKind: mark?.kind,
    linkedTxnId: mark?.linkedId,
  );

  final isIncome = ledgerClass == LedgerClass.income;
  // A key's direction is the payment's own (a clubbed anchor's is its net's),
  // so a held or transfer credit takes no spend key either.
  final isCredit = (i.group?.direction ?? i.direction) == Direction.credit;
  bool fits(String key) => incomeCategoryKeys.contains(key) == isCredit;
  final user = i.userCategory;
  if (user != null && fits(user)) {
    return result(user, CategorySource.userTxn, sub: i.userSubcategory);
  }
  final rule = i.ruleCategory;
  if (rule != null && fits(rule)) {
    return result(rule, CategorySource.userRule, sub: i.ruleSubcategory);
  }
  if (mark != null) return result(transferCategory, CategorySource.transfer);
  if (isIncome) {
    final hint = i.creditHint;
    // The bank's own wording beats a guess from the payer's name.
    if (hint != null) return result(hint.category, CategorySource.keyword);
    final payer = i.counterparty;
    final none = result(_otherIncomeCategory, CategorySource.none);
    // The user's own sorting of this very payer (by name or UPI id) beats a
    // word in its name.
    final same = learnedPayers[payeeKeyOf(upiId: i.upiId, counterparty: payer)];
    if (same != null) return result(same, CategorySource.learned);
    if (payer == null) return none;
    final word = incomeWordCategory(payer);
    if (word != null) return result(word, CategorySource.keyword);
    final taught = longestWordCategory(
      cleanPayee(payer).split(' '),
      learnedIncome,
    );
    return taught == null ? none : result(taught, CategorySource.learned);
  }
  if (ledgerClass != LedgerClass.spend) {
    return result(_otherCategory, CategorySource.none);
  }
  // The scan comes from this very payment, so its category beats the
  // directory's guess from the payee name.
  final scan = i.scanCategory;
  if (scan != null) return result(scan, CategorySource.scan);
  if (merchant != null) {
    return result(
      merchant.category,
      CategorySource.merchant,
      sub: merchant.subcategory,
    );
  }
  final txn = patternTxnOf(i)!;
  for (final p in patterns) {
    if (matchesRule(
      p.kind,
      p.rule,
      txn,
      payeeCounts,
      newPayeeMaxSeen: newPayeeMaxSeen,
    )) {
      return result(p.category, CategorySource.pattern, id: p.id);
    }
  }
  final name = i.counterparty;
  if (name == null) return result(_otherCategory, CategorySource.none);
  final cleaned = cleanPayee(name);
  final nameWords = cleaned.split(' ');
  final taught = longestWordCategory(nameWords, learned);
  if (taught != null) return result(taught, CategorySource.learned);
  final keyword = keywordCategory(cleaned, words);
  // A strong phrase of two or more words ("FAMILY RESTAURANT") is more
  // specific than one word of a custom category's name.
  final phrase = keyword != null && words.strongWordCount(cleaned) >= 2;
  final named = phrase ? null : longestWordCategory(nameWords, customNames);
  if (named != null) return result(named, CategorySource.keyword);
  return keyword == null
      ? result(_otherCategory, CategorySource.none)
      : result(keyword, CategorySource.keyword);
}

extension on CreditHint {
  String get category => switch (this) {
    CreditHint.refund => 'refund',
    CreditHint.interest => 'interest',
    CreditHint.cashback => 'cashback',
    CreditHint.salary => 'salary',
    CreditHint.dividend => 'investment_returns',
  };
}
