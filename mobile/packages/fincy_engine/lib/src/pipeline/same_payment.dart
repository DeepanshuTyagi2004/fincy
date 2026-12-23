import 'dart:convert';

import 'package:drift/drift.dart';

import '../ingest/channel.dart';
import '../store/database.dart';
import 'cash_parts.dart';
import 'classify_all.dart';

/// The kept payment of each copy, by the copy's id: the direct link.
Future<Map<int, int>> sameCopies(FincyDatabase db) async =>
    copiesIn(await _links(db));

Future<List<DecisionRow>> _links(FincyDatabase db) => (db.select(
  db.userDecisions,
)..where((d) => d.kind.equals(decisionSamePayment))).get();

Map<String, Object?> _valueOf(DecisionRow link) =>
    jsonDecode(link.value) as Map<String, Object?>;

/// [sameCopies] of decisions already read.
Map<int, int> copiesIn(Iterable<DecisionRow> decisions) => {
  for (final d in decisions)
    if (d.kind == decisionSamePayment) d.txnId: _valueOf(d)['kept']! as int,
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

/// Every copy under one of [roots], direct or not, each after the payment it
/// is a copy of: the order to unlink them in.
List<int> copiesUnder(Map<int, int> copies, Set<int> roots) {
  int depth(int id) => copies[id] == null ? 0 : 1 + depth(copies[id]!);
  return [
    for (final copy in copies.keys)
      if (roots.contains(rootOf(copies, copy))) copy,
  ]..sort((a, b) => depth(a).compareTo(depth(b)));
}

/// The payments the user typed in that have taken a copy's messages: by their
/// events alone they no longer look typed.
Future<Set<int>> typedKept(FincyDatabase db) async => {
  for (final link in await _links(db))
    if (_valueOf(link)['typed'] == true) _valueOf(link)['kept']! as int,
};

/// Deletes for good every copy whose messages are all emails, when the user
/// asks for those to go: undo could otherwise count it again. Its events stay
/// on the kept row, as for an email the app joined by itself. A copy of a
/// deleted one moves up to the payment above. No payment of [typed] is deleted.
Future<void> dropEmailCopies(FincyDatabase db, Set<int> typed) async {
  final links = await _links(db);
  final copies = copiesIn(links);
  final events = db.select(db.txnEvents).join([
    innerJoin(
      db.sourceEvents,
      db.sourceEvents.id.equalsExp(db.txnEvents.eventId),
    ),
  ]);
  final held = {
    for (final r in await events.get())
      r.readTable(db.txnEvents).eventId: (
        txnId: r.readTable(db.txnEvents).txnId,
        email: r.readTable(db.sourceEvents).channel == Channel.email.name,
      ),
  };
  final gone = <int>{};
  for (final link in links) {
    final holder = rootOf(copies, link.txnId);
    // What undo would give the copy back.
    final own = [
      for (final id in (_valueOf(link)['events']! as List).cast<int>())
        if (held[id]?.txnId == holder) held[id]!,
    ];
    if (!typed.contains(link.txnId) &&
        own.isNotEmpty &&
        own.every((e) => e.email)) {
      gone.add(link.txnId);
    }
  }
  for (final link in links) {
    var kept = copies[link.txnId]!;
    if (gone.contains(link.txnId) || !gone.contains(kept)) continue;
    while (gone.contains(kept)) {
      kept = copies[kept]!;
    }
    // What the link wrote went with the deleted row.
    await (db.update(db.userDecisions)..where(
          (d) =>
              d.txnId.equals(link.txnId) & d.kind.equals(decisionSamePayment),
        ))
        .write(
          UserDecisionsCompanion(
            value: Value(
              jsonEncode({
                'kept': kept,
                'events': _valueOf(link)['events'],
                'filled': const <String, String>{},
                'decisions': const <String, String>{},
              }),
            ),
          ),
        );
  }
  await db.deleteTransactions([...gone]);
}

/// Links two readings of one payment: one row is kept, the other becomes its
/// copy, is skipped by every reader of `transactions`, and hands the kept row
/// its messages. The copy's decision records what [unlinkCopy] puts back.
///
/// A kept row whose bank [isBank] does not accept (typed in, or told only by
/// a payment app) takes the copy's when that one is a bank.
///
/// Null, with nothing written, when both carry a split, a settle-up or a
/// clubbed group. Throws [ArgumentError] unless the two are different payments
/// of one amount and direction, neither a copy nor a cash part.
Future<({int keptId, int copyId})?> linkCopy(
  FincyDatabase db,
  int txnId,
  int otherId, {
  required bool Function(String bank) isBank,
}) => db.transaction(() async {
  final ids = [txnId, otherId];
  final rows = {
    for (final r in await (db.select(
      db.transactions,
    )..where((t) => t.id.isIn(ids))).get())
      r.id: r,
  };
  final cash = await cashParts(db);
  final links = await _links(db);
  final copies = copiesIn(links);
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
  final held = rows[kept]!.bank;
  final bank = !isBank(held) && isBank(rows[copy]!.bank)
      ? rows[copy]!.bank
      : null;
  final typed =
      !events.any((e) => e.txnId == kept) ||
      links.any(
        (l) => _valueOf(l)['kept'] == kept && _valueOf(l)['typed'] == true,
      );

  await _write(db, kept, {...filled, 'bank': ?bank});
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
          if (bank != null) 'bank': [held, bank],
          if (typed) 'typed': true,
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
      final row = await db.transactionById(kept);
      final has = _blanksOf(row);
      final filled = (undo['filled']! as Map).cast<String, String>();
      // The bank before and the one linking wrote.
      final bank = (undo['bank'] as List?)?.cast<String>();
      await _write(db, kept, {
        for (final MapEntry(:key, :value) in filled.entries)
          if (has[key] == value) key: null,
        if (bank != null && row.bank == bank.last) 'bank': bank.first,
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

/// Writes the columns that [values] names, the [_blanksOf] ones and the bank,
/// onto row [id].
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
      bank: values.containsKey('bank')
          ? Value(values['bank']!)
          : const Value.absent(),
    ),
  );
}
