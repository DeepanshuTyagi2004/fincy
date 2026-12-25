import 'package:drift/drift.dart';

import '../classify/classifier.dart';
import '../classify/learned_words.dart';
import '../classify/merchants.dart';
import '../classify/shop_words.dart';
import '../classify/transfers.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import '../parse/bundle.dart';
import '../rules/rules.dart';
import '../scan/scan_match.dart';
import '../store/database.dart';
import 'cash_parts.dart';
import 'classify_all.dart';
import 'same_payment.dart';

/// The fast tier gives up, and the full classify runs instead, when the new
/// rows and the rows they may pair with are more than this many.
const fastTierMaxRows = 200;

/// Classifies the transactions [ids] (rows an ingest wrote or updated) and
/// writes the result, without reading the whole ledger: the fast tier of
/// #134. Returns false, having written nothing, when the work is too big and
/// a full classify should run (see [fastTierMaxRows]).
///
/// It applies the same per-row rules as [classifyAll] (the helpers are
/// shared): merchant, payee rule, user decisions, unsure, scan, stored
/// confirmed patterns, the payee's spend count and transfer pairing. A
/// transfer pair is exact: the rows loaded are the closure of every row that
/// could pair with a new one, so the greedy pairing sees whole components.
/// An old row's stored group mark and scan match are kept as they are.
///
/// What only the full pass can answer is left to it: new pattern candidates,
/// linked groups for the new rows, and the other payment counts. It never
/// touches `pattern_candidates`, `txn_groups` or the `classifiedAt` cursor,
/// and deletes nothing.
Future<bool> classifyNew(
  FincyDatabase db,
  List<int> ids, {
  required MerchantDirectory merchants,
  required ShopWords words,
  required Map<String, BankTemplate> templates,
  String? userName,
  required DateTime nowUtc,
}) => db.transaction(() async {
  // Cash entries and copies are never classified.
  final skipped = {
    ...(await cashParts(db)).keys,
    ...(await sameCopies(db)).keys,
  };
  // An id ingest wrote may have been linked as a copy since.
  final fresh = await (db.select(
    db.transactions,
  )..where((t) => t.id.isIn(ids) & db.notACopy)).get();
  final byId = {for (final r in fresh) r.id: r};
  var frontier = fresh;
  while (frontier.isNotEmpty) {
    if (byId.length > fastTierMaxRows) return false;
    frontier = [
      for (final r in await _couldPairWith(db, frontier))
        if (!byId.containsKey(r.id) && !skipped.contains(r.id)) r,
    ];
    for (final r in frontier) {
      byId[r.id] = r;
    }
  }
  final rows = byId.values.toList();
  final rowIds = byId.keys.toList();

  final decisions = await decisionsByTxn(db, rowIds);
  final subcategories = await chosenSubcategories(db, rowIds);
  final templateIds = await templateIdsByTxn(db, rowIds);
  final appOnly = await notificationOnlyTxns(db, rowIds);
  final ambiguous = await ambiguousTxns(db, rowIds);
  final resolver = await loadResolver(db);
  final merchantOf = merchantsOf(rows, merchants);
  final marks = transferMarksOf(
    rows,
    decisions: decisions,
    templateIds: templateIds,
    notificationOnly: appOnly,
    templates: templates,
    merchantOf: merchantOf,
    userName: userName,
  );
  final stored = {
    for (final c in await (db.select(
      db.txnClassification,
    )..where((c) => c.txnId.isIn(rowIds))).get())
      c.txnId: c,
  };

  final unscanned = [
    for (final r in rows)
      classInputOf(
        r,
        decisions: decisions[r.id],
        templateIds: templateIds[r.id],
        fromPaymentApp: appOnly.contains(r.id),
        mark: marks[r.id],
        merchant: merchantOf[r.id],
        userSubcategory: subcategories[r.id],
        rule: resolver.ruleOf(
          upiId: r.upiId,
          counterparty: r.counterparty,
          merchantName: merchantOf[r.id]?.name,
        ),
      ),
  ];
  final scanCategory = await _scanCategories(db, unscanned, fresh, nowUtc);
  final inputs = [
    for (final i in unscanned)
      i
          .withScanCategory(scanCategory[i.id])
          .withGroup(_storedGroupOf(stored[i.id])),
  ];

  final payeeCounts = await _payeeCounts(db, inputs, rowIds);
  final confirmed = await confirmedPatterns(db);
  final learned = learnBySide(await _storedSamples(db), words);
  final customNames = await customNamesOf(db, words);
  final changed = <ClassRow>[];
  for (final i in inputs) {
    final row = classRowOf(
      i,
      classify(
        i,
        patterns: confirmed,
        payeeCounts: payeeCounts[i.id] ?? const {},
        words: words,
        learned: learned.spend,
        learnedIncome: learned.income,
        learnedPayers: learned.payers,
        customNames: customNames,
      ),
      decisions: decisions,
      templateIds: templateIds,
      ambiguous: ambiguous,
    );
    if (stored[i.id] != row) changed.add(row);
  }
  if (changed.isNotEmpty) {
    await db.batch(
      (b) => b.insertAll(
        db.txnClassification,
        changed,
        mode: InsertMode.insertOrReplace,
      ),
    );
  }
  return true;
});

/// The spend and income payments the user sorted, as the last classify stored
/// them: the fast tier does not load the whole ledger, so it learns from the
/// stored verdicts (`userTxn` and `userRule` only, never an earlier `learned`).
Future<List<LearnSample>> _storedSamples(FincyDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT t.counterparty AS name, t.upi_id AS upi, c.category AS cat, '
        'c.ledger_class AS cls '
        'FROM transactions t JOIN txn_classification c ON c.txn_id = t.id '
        "WHERE c.ledger_class IN ('spend', 'income') "
        'AND EXISTS (SELECT 1 FROM txn_events e WHERE e.txn_id = t.id) '
        'AND (t.counterparty IS NOT NULL OR t.upi_id IS NOT NULL) '
        'AND c.category_source IN (?, ?)',
        variables: [
          Variable.withString(CategorySource.userTxn.name),
          Variable.withString(CategorySource.userRule.name),
        ],
        readsFrom: {db.transactions, db.txnClassification, db.txnEvents},
      )
      .get();
  return [
    for (final r in rows)
      ?sampleOf(
        name: r.readNullable<String>('name'),
        upiId: r.readNullable<String>('upi'),
        category: r.read<String>('cat'),
        income: r.read<String>('cls') == LedgerClass.income.name,
      ),
  ];
}

/// The rows that could pair as own-account transfers with any of [rows]: the
/// same amount, and within [transferPairWindow] or sharing a reference, or a
/// card-bill receipt and the debits it could claim ([cardBillWindow]). A
/// superset of what the pairing accepts, which also checks the account.
Future<List<TxnRow>> _couldPairWith(FincyDatabase db, List<TxnRow> rows) {
  final byAmount = <int, List<TxnRow>>{};
  for (final r in rows) {
    byAmount.putIfAbsent(r.amountPaise, () => []).add(r);
  }
  return (db.select(db.transactions)..where((t) {
        Expression<bool> any = const Constant(false);
        for (final MapEntry(key: amount, value: same) in byAmount.entries) {
          final times = [for (final r in same) r.occurredAt]..sort();
          final refs = {
            for (final r in same)
              if (r.reference != null) r.reference!,
          };
          Expression<bool> near = t.occurredAt.isBetweenValues(
            times.first.subtract(transferPairWindow),
            times.last.add(transferPairWindow),
          );
          if (refs.isNotEmpty) near = near | t.reference.isIn(refs);
          // Card credits are few, so the long window stays cheap.
          near =
              near |
              (_isCardCredit(t) &
                  t.occurredAt.isBetweenValues(
                    times.first.subtract(cardBillAfterReceipt),
                    times.last.add(cardBillWindow),
                  ));
          final receipts = [
            for (final r in same)
              if (r.method == PaymentMethod.card.name &&
                  r.direction == Direction.credit.name)
                r.occurredAt,
          ]..sort();
          if (receipts.isNotEmpty) {
            near =
                near |
                t.occurredAt.isBetweenValues(
                  receipts.first.subtract(cardBillWindow),
                  receipts.last.add(cardBillAfterReceipt),
                );
          }
          any = any | (t.amountPaise.equals(amount) & near);
        }
        return any;
      }))
      .get();
}

Expression<bool> _isCardCredit($TransactionsTable t) =>
    t.method.equals(PaymentMethod.card.name) &
    t.direction.equals(Direction.credit.name);

GroupMark? _storedGroupOf(ClassRow? c) {
  final id = c?.groupId;
  if (c == null || id == null) return null;
  final role = c.groupRole;
  final amount = c.effectiveAmountPaise;
  final direction = c.effectiveDirection;
  return GroupMark(
    id,
    role: role == null ? null : GroupRole.values.byName(role),
    amount: amount == null ? null : Paise(amount),
    direction: direction == null ? null : Direction.values.byName(direction),
  );
}

/// The scan category of each payment a scan matched. A recorded match stays;
/// a scan not matched yet is offered only the [fresh] payments, and a match
/// is recorded.
Future<Map<int, String?>> _scanCategories(
  FincyDatabase db,
  List<ClassInput> inputs,
  List<TxnRow> fresh,
  DateTime nowUtc,
) async {
  final scans = await db.select(db.scanIntents).get();
  final categoryOf = <int, String?>{
    for (final s in scans)
      if (s.matchedTxnId != null) s.matchedTxnId!: scanCategoryOf(s),
  };
  final cutoff = nowUtc.subtract(scanRetention);
  final open = [
    for (final s in scans)
      if (s.matchedTxnId == null && !s.scannedAt.isBefore(cutoff)) s,
  ];
  if (open.isEmpty) return categoryOf;
  final freshIds = {for (final r in fresh) r.id};
  final matches = matchScans(
    [for (final s in open) scanIntentOf(s)],
    scanCandidatesOf([
      for (final i in inputs)
        if (freshIds.contains(i.id) && !categoryOf.containsKey(i.id)) i,
    ]),
  );
  for (final s in open) {
    final txnId = matches[s.id];
    if (txnId == null) continue;
    categoryOf[txnId] = scanCategoryOf(s);
    await (db.update(db.scanIntents)..where((r) => r.id.equals(s.id))).write(
      ScanIntentsCompanion(matchedTxnId: Value(txnId)),
    );
  }
  return categoryOf;
}

/// For each of [inputs] with a payee, by id: how many spend payments that
/// payee had up to and including it. The others are those of the ledger outside
/// [rowIds] as stored, plus those among [inputs] as they classify now.
// ponytail: the stored side matches payees by SQLite `lower(trim())`, so a
// payee with doubled inner spaces or non-ASCII capitals is undercounted until
// the full classify; only the "new payee" rule reads the count.
Future<Map<int, Map<String, int>>> _payeeCounts(
  FincyDatabase db,
  List<ClassInput> inputs,
  List<int> rowIds,
) async {
  final paid = <String, List<({DateTime at, int id})>>{};
  final mine = <({String key, DateTime at, int id})>[];
  for (final i in inputs) {
    final key = patternTxnOf(i)?.payeeKey;
    if (key == null) continue;
    mine.add((key: key, at: i.occurredAt, id: i.id));
    paid.putIfAbsent(key, () => []).add((at: i.occurredAt, id: i.id));
  }
  if (mine.isEmpty) return const {};
  final keys = paid.keys.toList();
  final rows = await db
      .customSelect(
        'SELECT lower(trim(coalesce(t.upi_id, t.counterparty))) AS k, '
        't.id AS id, t.occurred_at AS at FROM transactions t '
        'JOIN txn_classification c ON c.txn_id = t.id '
        "WHERE c.ledger_class = 'spend' AND NOT EXISTS (SELECT 1 FROM "
        'user_decisions d WHERE d.txn_id = t.id AND d.kind = '
        "'$decisionCashPart') AND t.id NOT IN "
        '(${List.filled(rowIds.length, '?').join(',')}) '
        'AND lower(trim(coalesce(t.upi_id, t.counterparty))) IN '
        '(${List.filled(keys.length, '?').join(',')})',
        variables: [
          for (final id in rowIds) Variable.withInt(id),
          for (final k in keys) Variable.withString(k),
        ],
        readsFrom: {db.transactions, db.txnClassification},
      )
      .get();
  for (final r in rows) {
    paid[r.read<String>('k')]!.add((
      at: r.read<DateTime>('at'),
      id: r.read<int>('id'),
    ));
  }
  return {
    for (final m in mine)
      m.id: {
        m.key: paid[m.key]!
            .where(
              (p) =>
                  p.at.isBefore(m.at) ||
                  p.at.isAtSameMomentAs(m.at) && p.id <= m.id,
            )
            .length,
      },
  };
}
