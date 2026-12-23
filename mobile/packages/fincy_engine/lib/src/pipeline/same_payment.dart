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

Set<int> _recorded(Map<String, Object?> link) => {
  ...(link['events']! as List).cast<int>(),
};

Expression<bool> _isLink($UserDecisionsTable d, int copyId) =>
    d.txnId.equals(copyId) & d.kind.equals(decisionSamePayment);

Future<void> _writeLink(
  FincyDatabase db,
  int copyId,
  Map<String, Object?> value,
) => (db.update(db.userDecisions)..where((d) => _isLink(d, copyId))).write(
  UserDecisionsCompanion(value: Value(jsonEncode(value))),
);

/// The messages of payment [id]: those on its row, or for a copy those its
/// link records that are still on the row it counts as.
Future<Set<int>> _messagesOf(
  FincyDatabase db,
  List<DecisionRow> links,
  int id,
) async {
  final held =
      await (db.select(db.txnEvents)
            ..where((e) => e.txnId.equals(rootOf(copiesIn(links), id))))
          .map((e) => e.eventId)
          .get();
  final own = links.where((l) => l.txnId == id).firstOrNull;
  return own == null
      ? held.toSet()
      : _recorded(_valueOf(own)).intersection(held.toSet());
}

/// Takes [events] out of what the links from [id] upward would move back.
Future<void> _forget(
  FincyDatabase db,
  Map<int, int> copies,
  int id,
  Set<int> events,
) async {
  for (var at = id; copies[at] != null; at = copies[at]!) {
    final link = await (db.select(
      db.userDecisions,
    )..where((d) => _isLink(d, at))).getSingle();
    final value = _valueOf(link);
    await _writeLink(db, at, {
      ...value,
      'events': [..._recorded(value).difference(events)],
    });
  }
}

/// Deletes for good every copy whose messages are all emails, when the user
/// asks for those to go: undo could otherwise count it again. Its events stay
/// on the kept row, as for an email the app joined by itself. A copy of a
/// deleted one moves up to the payment above. A payment the user typed in is
/// never deleted, and one left with no copy gives up its emails.
Future<void> dropEmailCopies(FincyDatabase db) async {
  final links = await _links(db);
  final copies = copiesIn(links);
  final typed = {
    for (final link in links)
      if (_valueOf(link)['typed'] == true) copies[link.txnId]!,
  };
  final emails = {
    ...await (db.select(db.sourceEvents)
          ..where((e) => e.channel.equals(Channel.email.name)))
        .map((e) => e.id)
        .get(),
  };
  final gone = <int>{};
  for (final link in links) {
    // What undo would give the copy back.
    final own = await _messagesOf(db, links, link.txnId);
    if (!typed.contains(link.txnId) &&
        own.isNotEmpty &&
        emails.containsAll(own)) {
      gone.add(link.txnId);
    }
  }
  for (final link in links) {
    if (gone.contains(link.txnId)) {
      await _forget(db, copies, copies[link.txnId]!, _recorded(_valueOf(link)));
    }
  }
  for (final link in await _links(db)) {
    var kept = copies[link.txnId]!;
    if (gone.contains(link.txnId) || !gone.contains(kept)) continue;
    while (gone.contains(kept)) {
      kept = copies[kept]!;
    }
    // What the link wrote went with the deleted row.
    await _writeLink(db, link.txnId, {
      'kept': kept,
      'events': _valueOf(link)['events'],
      'filled': const <String, String>{},
      'decisions': const <String, String>{},
    });
  }
  await db.deleteTransactions([...gone]);

  final left = await _links(db);
  final kept = copiesIn(left);
  for (final id in typed.difference({...kept.values})) {
    final mail = (await _messagesOf(db, left, id)).intersection(emails);
    await _forget(db, kept, id, mail);
    await (db.delete(
      db.txnEvents,
    )..where((e) => e.txnId.equals(id) & e.eventId.isIn(mail))).go();
  }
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
/// "not a payment" it lifted comes back. A kept payment the user typed in also
/// gives the copy the messages that joined it since: it had none of its own.
/// A bank taken from the copy stays while a message on the kept row names one
/// ([isBank]).
/// Throws [ArgumentError] unless [copyId] is a copy.
Future<void> unlinkCopy(
  FincyDatabase db,
  int copyId, {
  required bool Function(String bank) isBank,
}) => db.transaction(() async {
  final links = await _links(db);
  final link = links.where((l) => l.txnId == copyId).firstOrNull;
  if (link == null) {
    throw ArgumentError.value(copyId, 'copyId', 'not a copy');
  }
  final undo = _valueOf(link);
  final kept = undo['kept']! as int;
  final copies = copiesIn(links);
  // The kept payment may have become a copy since: its messages moved on.
  final holder = rootOf(copies, kept);
  final siblings = [
    for (final l in links)
      if (l.txnId != copyId && _valueOf(l)['kept'] == kept) l,
  ];
  final messages = await _messagesOf(db, links, kept);
  final mine = _recorded(undo);
  // Joined the typed row by itself: no link to it records them.
  final since = undo['typed'] == true
      ? messages.difference({
          ...mine,
          for (final l in siblings) ..._recorded(_valueOf(l)),
        })
      : <int>{};
  // A typed payment that is a copy now leaves those with the one above.
  final moving = {...mine, if (holder == kept) ...since};
  await (db.update(db.txnEvents)
        ..where((e) => e.txnId.equals(holder) & e.eventId.isIn(moving)))
      .write(TxnEventsCompanion(txnId: Value(copyId)));
  await _forget(db, copies, kept, {...mine, ...since});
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
  final banks =
      await (db.select(db.sourceEvents)
            ..where((e) => e.id.isIn(messages.difference({...mine, ...since}))))
          .map((e) => e.bank)
          .get();
  final named = banks.nonNulls.any(isBank);
  // Another copy's undo takes it back once its messages are gone too.
  if (named && bank != null && siblings.isNotEmpty) {
    await _writeLink(db, siblings.first.txnId, {
      ..._valueOf(siblings.first),
      'bank': bank,
    });
  }
  await _write(db, kept, {
    for (final MapEntry(:key, :value) in filled.entries)
      if (has[key] == value) key: null,
    if (!named && bank != null && row.bank == bank.last) 'bank': bank.first,
  });
  await (db.delete(db.userDecisions)..where((d) => _isLink(d, copyId))).go();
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
