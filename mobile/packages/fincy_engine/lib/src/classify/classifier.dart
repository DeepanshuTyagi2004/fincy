import '../domain/money.dart';
import '../domain/transaction.dart';
import '../patterns/patterns.dart';
import 'merchants.dart';
import 'transfers.dart';

/// Who chose a transaction's category, strongest first.
enum CategorySource {
  userTxn,
  userRule,
  transfer,
  scan,
  merchant,
  pattern,
  keyword,
  none,
}

/// Category of a transfer row; it is out of spend, so this is only a label.
const transferCategory = 'personal_transfer';

const _otherCategory = 'other';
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
    this.userTransfer,
    this.excluded = false,
    this.mark,
    this.merchant,
    this.ruleCategory,
    this.scanCategory,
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

  /// The category from the MCC of a scan that matched this payment.
  final String? scanCategory;

  /// This input with [scanCategory] set.
  ClassInput withScanCategory(String? category) => ClassInput(
    id: id,
    amount: amount,
    direction: direction,
    ingestClass: ingestClass,
    occurredAt: occurredAt,
    counterparty: counterparty,
    upiId: upiId,
    userCategory: userCategory,
    userTransfer: userTransfer,
    excluded: excluded,
    mark: mark,
    merchant: merchant,
    ruleCategory: ruleCategory,
    scanCategory: category,
  );
}

/// The verdict for one transaction.
final class ClassResult {
  const ClassResult({
    required this.ledgerClass,
    required this.category,
    required this.source,
    this.merchantId,
    this.patternId,
    this.transferKind,
    this.linkedTxnId,
  });

  final LedgerClass ledgerClass;
  final String category;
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

/// The class after the user's decisions and the detected marks. A row the
/// user excluded is `needsReview` whatever else says.
LedgerClass effectiveClass(ClassInput i) => i.excluded
    ? LedgerClass.needsReview
    : _effectiveMark(i) == null
    ? i.ingestClass
    : LedgerClass.transfer;

/// A spend payment as the pattern detectors read it. Null unless [i] is
/// spend. [PatternTxn.atIst] is IST wall time, built as a non-UTC value.
PatternTxn? patternTxnOf(ClassInput i) {
  if (effectiveClass(i) != LedgerClass.spend) return null;
  final ist = i.occurredAt.toUtc().add(_istShift);
  return PatternTxn(
    id: i.id,
    paise: i.amount.value,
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
/// only), a name keyword, `other`.
/// Credits get a category only from the first two.
ClassResult classify(
  ClassInput i, {
  List<ConfirmedPattern> patterns = const [],
  Map<String, int> payeeCounts = const {},
  int newPayeeMaxSeen = 2,
}) {
  final mark = _effectiveMark(i);
  final ledgerClass = effectiveClass(i);
  final merchant = i.merchant;
  ClassResult result(String category, CategorySource source, {String? id}) =>
      ClassResult(
        ledgerClass: ledgerClass,
        category: category,
        source: source,
        merchantId: merchant?.id,
        patternId: id,
        transferKind: mark?.kind,
        linkedTxnId: mark?.linkedId,
      );

  final user = i.userCategory;
  if (user != null) return result(user, CategorySource.userTxn);
  final rule = i.ruleCategory;
  if (rule != null) return result(rule, CategorySource.userRule);
  if (mark != null) return result(transferCategory, CategorySource.transfer);
  if (ledgerClass != LedgerClass.spend) {
    return result(_otherCategory, CategorySource.none);
  }
  // The scan comes from this very payment, so its category beats the
  // directory's guess from the payee name.
  final scan = i.scanCategory;
  if (scan != null) return result(scan, CategorySource.scan);
  if (merchant != null) {
    return result(merchant.category, CategorySource.merchant);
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
  final keyword = name == null ? null : keywordCategory(cleanPayee(name));
  return keyword == null
      ? result(_otherCategory, CategorySource.none)
      : result(keyword, CategorySource.keyword);
}
