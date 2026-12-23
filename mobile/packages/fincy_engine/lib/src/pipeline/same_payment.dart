import 'dart:convert';

import 'package:drift/drift.dart';

import '../store/database.dart';
import 'cash_parts.dart';
import 'classify_all.dart';

/// The kept payment of each copy, by the copy's id: the direct link.
Future<Map<int, int>> sameCopies(FincyDatabase db) async => copiesIn(
  await (db.select(
    db.userDecisions,
  )..where((d) => d.kind.equals(decisionSamePayment))).get(),
);

/// [sameCopies] of decisions already read.
Map<int, int> copiesIn(Iterable<DecisionRow> decisions) => {
  for (final d in decisions)
    if (d.kind == decisionSamePayment)
      d.txnId: (jsonDecode(d.value) as Map<String, Object?>)['kept']! as int,
};

/// The payment [id] counts as: itself, or for a copy the one at the end of
/// its chain of links.
int rootOf(Map<int, int> copies, int id) {
  var at = id;
  while (copies[at] != null) {
    at = copies[at]!;
  }
  return at;
}

/// Links two readings of one payment: one row is kept, the other becomes its
/// copy, is skipped by every reader of `transactions`, and hands the kept row
/// its messages. The copy's decision records what [unlinkCopy] puts back.
///
/// Null, with nothing written, when both carry a split, a settle-up or a
/// clubbed group. Throws [ArgumentError] unless the two are different payments
/// of one amount and direction, neither a copy nor a cash part.
Future<({int keptId, int copyId})?> linkCopy(
  FincyDatabase db,
  int txnId,
  int otherId,
) => db.transaction(() async {
  final ids = [txnId, otherId];
  final rows = {
    for (final r in await (db.select(
      db.transactions,
    )..where((t) => t.id.isIn(ids))).get())
      r.id: r,
  };
  final cash = await cashParts(db);
  final copies = await sameCopies(db);
  final a = rows[txnId];
  final b = rows[otherId];
  if (txnId == otherId ||
      a == null ||
      b == null ||
      ids.any(cash.containsKey) ||
      ids.any(copies.containsKey) ||
      a.amountPaise != b.amountPaise ||
      a.direction != b.direction) {
    throw ArgumentError.value(ids, 'ids', 'not two readings of one payment');
  }

  final decisions = await decisionsByTxn(db, ids);
  final events = await (db.select(
    db.txnEvents,
  )..where((e) => e.txnId.isIn(ids))).get();
  final clubbed = await _clubbed(db, ids);
  bool tied(int id) =>
      clubbed.contains(id) ||
      decisions[id]?[decisionSplitShare] != null ||
      decisions[id]?[decisionSettlementLink] != null;
  if (tied(txnId) && tied(otherId)) return null;
  // Each weight beats all below it, so the first rule that separates the two
  // decides; a draw keeps the opened payment.
  int rank(int id) =>
      (tied(id) ? 4 : 0) +
      (decisions[id]?[decisionExclude] == null ? 2 : 0) +
      (events.any((e) => e.txnId == id) ? 1 : 0);
  final kept = rank(otherId) > rank(txnId) ? otherId : txnId;
  final copy = kept == txnId ? otherId : txnId;

  final mine = decisions[kept] ?? const {};
  final theirs = decisions[copy] ?? const {};
  // Linking says the payment is real, unless the user said both are none.
  final real = mine[decisionExclude] == null || theirs[decisionExclude] == null;
  final lifted = real ? mine[decisionExclude] : null;
  final copied = {
    for (final kind in const [decisionCategory, decisionNote, decisionTransfer])
      if (mine[kind] == null) kind: ?theirs[kind],
    if (real && mine[decisionLooksRight] == null) decisionLooksRight: 'true',
  };
  final other = _blanksOf(rows[copy]!);
  final filled = {
    for (final MapEntry(:key, :value) in _blanksOf(rows[kept]!).entries)
      if (value == null && other[key] != null) key: other[key],
  };
  final moved = [
    for (final e in events)
      if (e.txnId == copy) e.eventId,
  ];

  await _write(db, kept, filled);
  await (db.update(db.txnEvents)..where((e) => e.txnId.equals(copy))).write(
    TxnEventsCompanion(txnId: Value(kept)),
  );
  await leaveGroups(db, copy, onlyStatus: groupSuggested);
  if (lifted != null) {
    await (db.delete(db.userDecisions)
          ..where((d) => d.txnId.equals(kept) & d.kind.equals(decisionExclude)))
        .go();
  }
  // The copy has no verdict. The kept row's goes too, so a link the app did
  // not live to classify is classified at the next open.
  await (db.delete(db.txnClassification)..where((c) => c.txnId.isIn(ids))).go();
  // Marks what linking writes, for [unlinkCopy]. Times are kept in seconds: a
  // second back, so an answer the user gives right after is never taken for it.
  final stamp = DateTime.now().toUtc().subtract(const Duration(seconds: 1));
  await db.batch(
    (batch) => batch.insertAll(db.userDecisions, [
      for (final MapEntry(key: kind, :value) in copied.entries)
        UserDecisionsCompanion.insert(
          txnId: kept,
          kind: kind,
          value: value,
          decidedAt: stamp,
        ),
      UserDecisionsCompanion.insert(
        txnId: copy,
        kind: decisionSamePayment,
        value: jsonEncode({
          'kept': kept,
          'events': moved,
          'filled': filled,
          'decisions': copied,
          'lifted': ?lifted,
        }),
        decidedAt: stamp,
      ),
    ]),
  );
  return (keptId: kept, copyId: copy);
});

/// Undoes [linkCopy]: the copy gets back the messages the kept payment still
/// holds, what linking wrote on the kept row goes while it is unchanged, and a
/// "not a payment" it lifted comes back.
/// Throws [ArgumentError] unless [copyId] is a copy.
Future<void> unlinkCopy(FincyDatabase db, int copyId) =>
    db.transaction(() async {
      Expression<bool> isLink($UserDecisionsTable d) =>
          d.txnId.equals(copyId) & d.kind.equals(decisionSamePayment);
      final link = await (db.select(
        db.userDecisions,
      )..where(isLink)).getSingleOrNull();
      if (link == null) {
        throw ArgumentError.value(copyId, 'copyId', 'not a copy');
      }
      final undo = jsonDecode(link.value) as Map<String, Object?>;
      final kept = undo['kept']! as int;
      // The kept payment may have become a copy since: its messages moved on.
      final holder = rootOf(await sameCopies(db), kept);
      await (db.update(db.txnEvents)..where(
            (e) =>
                e.txnId.equals(holder) &
                e.eventId.isIn((undo['events']! as List).cast<int>()),
          ))
          .write(TxnEventsCompanion(txnId: Value(copyId)));
      // An answer linking copied carries the link's time; one the user has
      // given since has its own, also when it says the same.
      final copied = (undo['decisions']! as Map).cast<String, String>();
      await (db.delete(db.userDecisions)..where(
            (d) =>
                d.txnId.equals(kept) &
                d.kind.isIn(copied.keys) &
                d.decidedAt.equals(link.decidedAt),
          ))
          .go();
      final lifted = undo['lifted'] as String?;
      if (lifted != null) {
        // Ignored when the user has marked it again since.
        await db
            .into(db.userDecisions)
            .insert(
              UserDecisionsCompanion.insert(
                txnId: kept,
                kind: decisionExclude,
                value: lifted,
                decidedAt: DateTime.now().toUtc(),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      final has = _blanksOf(await db.transactionById(kept));
      final filled = (undo['filled']! as Map).cast<String, String>();
      await _write(db, kept, {
        for (final MapEntry(:key, :value) in filled.entries)
          if (has[key] == value) key: null,
      });
      await (db.delete(db.userDecisions)..where(isLink)).go();
    });

/// Those of [ids] that are in a clubbed group.
Future<Set<int>> _clubbed(FincyDatabase db, List<int> ids) async {
  final clubs = db.selectOnly(db.txnGroups)
    ..addColumns([db.txnGroups.id])
    ..where(db.txnGroups.status.equals(groupClubbed));
  return {
    ...await (db.select(db.txnGroupMembers)
          ..where((m) => m.txnId.isIn(ids) & m.groupId.isInQuery(clubs)))
        .map((m) => m.txnId)
        .get(),
  };
}

/// The columns of [row] a copy can fill when the kept row has none.
Map<String, String?> _blanksOf(TxnRow row) => {
  'counterparty': row.counterparty,
  'upiId': row.upiId,
  'reference': row.reference,
  'accountLast4': row.accountLast4,
  'creditHint': row.creditHint,
};

/// Writes the [_blanksOf] columns that [values] names onto row [id].
Future<void> _write(FincyDatabase db, int id, Map<String, String?> values) {
  Value<String?> of(String name) =>
      values.containsKey(name) ? Value(values[name]) : const Value.absent();
  return (db.update(db.transactions)..where((t) => t.id.equals(id))).write(
    TransactionsCompanion(
      counterparty: of('counterparty'),
      upiId: of('upiId'),
      reference: of('reference'),
      accountLast4: of('accountLast4'),
      creditHint: of('creditHint'),
    ),
  );
}
