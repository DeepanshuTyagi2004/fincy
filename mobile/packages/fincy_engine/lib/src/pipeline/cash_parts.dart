import 'package:drift/drift.dart';

import '../domain/transaction.dart';
import '../engine.dart' show manualBank;
import '../store/database.dart';
import 'classify_all.dart';

/// The part of a split share paid some other way than the payment (#203): the
/// decision is on the cash entry and its value is the payment's id.
const decisionCashPart = 'cashPart';

/// On a payment whose cash entry the user deleted: the share at that time.
/// While the share stays the same, the entry stays gone.
const decisionCashDismissed = 'cashDismissed';

/// The payment behind each cash entry, by the entry's id.
Future<Map<int, int>> cashParts(FincyDatabase db) async => {
  for (final d in await (db.select(
    db.userDecisions,
  )..where((d) => d.kind.equals(decisionCashPart))).get())
    d.txnId: int.parse(d.value),
};

/// Makes the cash entries match the stored split shares: one for each debit
/// whose share is above what it paid, unless it is "not a payment" or the user
/// deleted the entry for that share. A cash entry has no source events, like a
/// hand-added one, and follows its payment's date and payee. Writes nothing
/// when everything already matches.
Future<void> syncCashParts(FincyDatabase db) async {
  final decisions = await decisionsByTxn(db);
  if (decisions.values.every(
    (d) =>
        d[decisionSplitShare] == null &&
        d[decisionCashPart] == null &&
        d[decisionCashDismissed] == null,
  )) {
    return;
  }
  final rows = {
    for (final r in await db.select(db.transactions).get()) r.id: r,
  };
  final scans = {
    for (final s in await db.select(db.scanIntents).get())
      if (s.matchedTxnId != null) s.matchedTxnId!: s,
  };
  final entries = {
    for (final MapEntry(:key, :value) in (await cashParts(db)).entries)
      value: key,
  };
  final gone = <int>{...entries.values};
  for (final MapEntry(key: id, value: decided) in decisions.entries) {
    final paid = rows[id];
    final split = paid?.direction == Direction.debit.name
        ? parseSplitShare(decided[decisionSplitShare])
        : null;
    // With no split amount the payment was the whole split: a share above it
    // only means the amount was corrected since, not that cash was paid.
    final share = split?.splitAmount == null ? null : split!.share;
    final dismissed = decided[decisionCashDismissed];
    if (dismissed != null && dismissed != '$share') {
      await (db.delete(db.userDecisions)..where(
            (d) => d.txnId.equals(id) & d.kind.equals(decisionCashDismissed),
          ))
          .go();
    }
    if (share == null ||
        share <= paid!.amountPaise ||
        decided[decisionExclude] != null ||
        dismissed == '$share') {
      continue;
    }
    final wanted = TransactionsCompanion(
      amountPaise: Value(share - paid.amountPaise),
      direction: Value(paid.direction),
      ledgerClass: Value(paid.ledgerClass),
      occurredAt: Value(paid.occurredAt),
      bank: const Value(manualBank),
      method: Value(PaymentMethod.other.name),
      counterparty: Value(paid.counterparty ?? scans[id]?.pn),
      upiId: Value(paid.upiId ?? scans[id]?.pa),
    );
    final entry = entries[id];
    if (entry == null) {
      final added = await db.into(db.transactions).insert(wanted);
      await db
          .into(db.userDecisions)
          .insert(
            UserDecisionsCompanion.insert(
              txnId: added,
              kind: decisionCashPart,
              value: '$id',
              decidedAt: DateTime.now().toUtc(),
            ),
          );
      continue;
    }
    gone.remove(entry);
    final has = rows[entry]!;
    if (has.amountPaise != wanted.amountPaise.value ||
        !has.occurredAt.isAtSameMomentAs(paid.occurredAt) ||
        has.counterparty != wanted.counterparty.value ||
        has.upiId != wanted.upiId.value) {
      await (db.update(
        db.transactions,
      )..where((t) => t.id.equals(entry))).write(wanted);
    }
  }
  if (gone.isNotEmpty) await db.deleteTransactions([...gone]);
}
