import 'dart:convert';

import 'package:drift/drift.dart';

import '../classify/classifier.dart';
import '../classify/merchants.dart';
import '../classify/transfers.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import '../parse/bundle.dart';
import '../parse/generic.dart';
import '../patterns/patterns.dart';
import '../rules/rules.dart';
import '../store/database.dart';

/// A dismissed pattern may come back after this long.
const dismissalPeriod = Duration(days: 60);

/// Decision kinds stored in `user_decisions.kind`.
const decisionCategory = 'category';
const decisionTransfer = 'transfer';
const decisionLooksRight = 'looksRight';

const _insightKinds = {
  PatternKind.foodDelivery,
  PatternKind.quickCommerce,
  PatternKind.dayParts,
};

/// Re-derives every transaction's class and category and the pattern
/// candidates, and writes them in one database transaction. The only writer
/// of `txn_classification` and `pattern_candidates`.
Future<void> classifyAll(
  FincyDatabase db, {
  required MerchantDirectory merchants,
  required Map<String, BankTemplate> templates,
  String? userName,
  required DateTime nowUtc,
}) => db.transaction(() async {
  final rows = await db.select(db.transactions).get();
  final decisions = await _decisionsByTxn(db);
  final templateIds = await _templateIdsByTxn(db);
  final resolver = await loadResolver(db);
  final merchantOf = {
    for (final r in rows)
      r.id: merchants.match(counterparty: r.counterparty, upiId: r.upiId),
  };

  // A row the user decided is kept out of detection, so an undo on one leg
  // of a pair frees the other leg too.
  final undecided = [
    for (final r in rows)
      if (decisions[r.id]?[decisionTransfer] == null) r,
  ];
  final marks = findTransfers(
    [
      for (final r in undecided)
        TransferTxn(
          id: r.id,
          amount: Paise(r.amountPaise),
          direction: Direction.values.byName(r.direction),
          at: r.occurredAt.toUtc(),
          bank: r.bank,
          account: r.accountLast4,
          counterparty: r.counterparty,
          upiId: r.upiId,
          reference: r.reference,
          kind: _isCardPayment(templateIds[r.id], templates)
              ? TemplateKind.cardPayment
              : TemplateKind.payment,
          merchant: merchantOf[r.id] != null,
        ),
    ],
    userName: userName,
    merchants: merchants,
  );

  final inputs = [
    for (final r in rows)
      ClassInput(
        id: r.id,
        amount: Paise(r.amountPaise),
        direction: Direction.values.byName(r.direction),
        ingestClass: LedgerClass.values.byName(r.ledgerClass),
        occurredAt: r.occurredAt.toUtc(),
        counterparty: r.counterparty,
        upiId: r.upiId,
        userCategory: decisions[r.id]?[decisionCategory],
        userTransfer: switch (decisions[r.id]?[decisionTransfer]) {
          null => null,
          final v => v == 'true',
        },
        mark: marks[r.id],
        merchant: merchantOf[r.id],
        ruleCategory: resolver.ruleCategoryOf(
          upiId: r.upiId,
          counterparty: r.counterparty,
        ),
      ),
  ];

  final patternTxns = [for (final i in inputs) ?patternTxnOf(i)];
  final detected = detectPatterns(patternTxns, nowUtc: nowUtc);
  final payeeCounts = <String, int>{};
  for (final t in patternTxns) {
    if (t.payeeKey != null) {
      payeeCounts.update(t.payeeKey!, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  await _savePatterns(db, detected, nowUtc);
  final confirmed = await _confirmedPatterns(db);

  final classRows = <TxnClassificationCompanion>[];
  for (final i in inputs) {
    final result = classify(i, patterns: confirmed, payeeCounts: payeeCounts);
    final ids = templateIds[i.id] ?? const [];
    final unsure =
        ids.isNotEmpty &&
        ids.every((id) => id == genericTemplateId) &&
        decisions[i.id]?[decisionLooksRight] == null;
    classRows.add(
      TxnClassificationCompanion.insert(
        txnId: Value(i.id),
        ledgerClass: result.ledgerClass.name,
        category: result.category,
        categorySource: result.source.name,
        merchantId: Value(result.merchantId),
        patternId: Value(result.patternId),
        transferKind: Value(result.transferKind?.name),
        linkedTxnId: Value(result.linkedTxnId),
        unsure: unsure,
      ),
    );
  }
  await db.delete(db.txnClassification).go();
  await db.batch((b) => b.insertAll(db.txnClassification, classRows));
  await db.setCursor(
    classifiedAt,
    nowUtc.millisecondsSinceEpoch ~/ Duration.millisecondsPerSecond,
  );
});

bool _isCardPayment(List<String?>? ids, Map<String, BankTemplate> templates) =>
    ids != null &&
    ids.any((id) => templates[id]?.kind == TemplateKind.cardPayment);

Future<Map<int, Map<String, String>>> _decisionsByTxn(FincyDatabase db) async {
  final byTxn = <int, Map<String, String>>{};
  for (final d in await db.select(db.userDecisions).get()) {
    byTxn.putIfAbsent(d.txnId, () => {})[d.kind] = d.value;
  }
  return byTxn;
}

Future<Map<int, List<String?>>> _templateIdsByTxn(FincyDatabase db) async {
  final query = db.select(db.txnEvents).join([
    innerJoin(
      db.sourceEvents,
      db.sourceEvents.id.equalsExp(db.txnEvents.eventId),
    ),
  ]);
  final byTxn = <int, List<String?>>{};
  for (final row in await query.get()) {
    byTxn
        .putIfAbsent(row.read(db.txnEvents.txnId)!, () => [])
        .add(row.read(db.sourceEvents.templateId));
  }
  return byTxn;
}

Future<List<ConfirmedPattern>> _confirmedPatterns(FincyDatabase db) async {
  final rows = await (db.select(
    db.patternCandidates,
  )..where((p) => p.status.equals(PatternStatus.confirmed.name))).get();
  return [
    for (final p in rows)
      if (p.ruleJson != null && p.category != null)
        ConfirmedPattern(
          id: p.id,
          kind: PatternKind.values.byName(p.kind),
          rule: PatternRule.fromJson(
            jsonDecode(p.ruleJson!) as Map<String, Object?>,
          ),
          category: p.category!,
        ),
  ];
}

/// Merges fresh detections into `pattern_candidates`. A confirmed or turned
/// off row keeps its rule and category; a dismissed row stays dismissed until
/// [dismissalPeriod] passes or its evidence doubles; a suggested or insight
/// row that is no longer detected is deleted.
Future<void> _savePatterns(
  FincyDatabase db,
  List<PatternCandidate> detected,
  DateTime nowUtc,
) async {
  final stored = {
    for (final p in await db.select(db.patternCandidates).get()) p.id: p,
  };
  final seen = <String>{};
  for (final c in detected) {
    seen.add(c.id);
    final old = stored[c.id];
    final facts = jsonEncode(c.facts);
    final fresh = PatternCandidatesCompanion.insert(
      id: c.id,
      kind: c.kind.name,
      ruleJson: Value(c.rule == null ? null : jsonEncode(c.rule!.toJson())),
      category: Value(c.category),
      status: _insightKinds.contains(c.kind)
          ? PatternStatus.insight.name
          : c.status.name,
      evidence: c.evidence,
      factsJson: facts,
      updatedAt: nowUtc,
    );
    if (old == null || old.status == PatternStatus.suggested.name) {
      await db.into(db.patternCandidates).insertOnConflictUpdate(fresh);
      continue;
    }
    final status = _statusOf(old, c, nowUtc);
    final back = status == PatternStatus.suggested.name;
    await (db.update(
      db.patternCandidates,
    )..where((p) => p.id.equals(c.id))).write(
      PatternCandidatesCompanion(
        status: Value(status),
        evidence: Value(c.evidence),
        factsJson: Value(facts),
        updatedAt: Value(nowUtc),
        dismissedAt: back ? const Value(null) : const Value.absent(),
        dismissedEvidence: back ? const Value(null) : const Value.absent(),
      ),
    );
  }
  final stale = [
    for (final p in stored.values)
      if (!seen.contains(p.id) &&
          (p.status == PatternStatus.suggested.name ||
              p.status == PatternStatus.insight.name))
        p.id,
  ];
  await (db.delete(db.patternCandidates)..where((p) => p.id.isIn(stale))).go();
}

String _statusOf(PatternRow old, PatternCandidate c, DateTime nowUtc) {
  if (old.status != PatternStatus.dismissed.name) return old.status;
  final at = old.dismissedAt;
  final evidence = old.dismissedEvidence;
  final expired = at != null && nowUtc.difference(at) >= dismissalPeriod;
  final doubled = evidence != null && c.evidence >= 2 * evidence;
  return expired || doubled ? PatternStatus.suggested.name : old.status;
}
