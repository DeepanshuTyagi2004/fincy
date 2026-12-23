import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/accounts.dart';
import '../ingest/channel.dart';
import '../store/database.dart';
import 'cash_parts.dart';
import 'classify_all.dart';

/// How the engine judges bank names: [isBank] says a name is a bank's, not
/// typed in or a payment app's; [sameBank] that two names are one bank.
typedef Banks = ({
  bool Function(String bank) isBank,
  bool Function(String a, String b) sameBank,
});

/// The kept payment of each copy, by the copy's id: the direct link.
Future<Map<int, int>> sameCopies(FincyDatabase db) async =>
    copiesIn(await _linkRows(db));

Future<List<DecisionRow>> _linkRows(FincyDatabase db) => (db.select(
  db.userDecisions,
)..where((d) => d.kind.equals(decisionSamePayment))).get();

Map<String, Object?> _valueOf(DecisionRow link) =>
    jsonDecode(link.value) as Map<String, Object?>;

/// [sameCopies] of decisions already read.
Map<int, int> copiesIn(Iterable<DecisionRow> decisions) => {
  for (final d in decisions)
    if (d.kind == decisionSamePayment) d.txnId: _valueOf(d)['kept']! as int,
};

/// One reading of a payment: its row, the messages that came to it, whether the user typed it in, and whether its bank is open: a bank
/// app's alert with no account may have paid from another bank.
typedef Reading = ({
  TxnRow row,
  List<SourceEvent> messages,
  bool typed,
  bool open,
});

/// What matching a message or a statement line to a payment needs of the
/// links: by copy, the payment it is a copy of; and the readings of a payment,
/// given its copies at any depth and the messages it holds.
Future<
  ({
    Map<int, int> copies,
    List<Reading> Function(
      TxnRow row,
      List<TxnRow> under,
      Map<int, SourceEvent> events,
    )
    readings,
  })
>
sameReadings(FincyDatabase db) async {
  final links = await _Links.read(db);
  Reading reading(TxnRow row, List<SourceEvent> events) {
    final typed = events.isEmpty || links.isTyped(row.id);
    return (
      row: links.unfilled(row),
      messages: events,
      typed: typed,
      open: !typed && events.every(_leavesBankOpen),
    );
  }

  return (
    copies: links.copies,
    readings: (TxnRow row, List<TxnRow> under, Map<int, SourceEvent> events) {
      if (under.isEmpty) {
        return [
          reading(row, [...events.values]),
        ];
      }
      final brought = links.brought(row.id);
      final own = [
        for (final MapEntry(:key, :value) in events.entries)
          if (!brought.contains(key)) value,
      ];
      final (row: was, messages: _, :typed, :open) = reading(row, own);
      return [
        (row: was, messages: const <SourceEvent>[], typed: typed, open: open),
        // What joined since may tell of an account the row does not have.
        for (final e in own)
          (
            row: was.copyWith(
              bank: e.bank,
              accountLast4: Value(e.accountLast4),
              counterparty: Value(e.counterparty),
              upiId: Value(e.upiId),
              reference: Value(e.reference),
              method: e.method,
            ),
            messages: [e],
            typed: false,
            open: _leavesBankOpen(e),
          ),
        for (final c in under)
          reading(c, [for (final id in links.recorded(c.id)) events[id]!]),
      ];
    },
  );
}

/// The messages of each of [txnIds] that has any, by their ids.
Future<Map<int, Map<int, SourceEvent>>> messagesOf(
  FincyDatabase db,
  Iterable<int> txnIds,
) async {
  final query = db.select(db.txnEvents).join([
    innerJoin(
      db.sourceEvents,
      db.sourceEvents.id.equalsExp(db.txnEvents.eventId),
    ),
  ])..where(db.txnEvents.txnId.isIn(txnIds));
  final messages = <int, Map<int, SourceEvent>>{};
  for (final r in await query.get()) {
    final link = r.readTable(db.txnEvents);
    (messages[link.txnId] ??= {})[link.eventId] = r.readTable(db.sourceEvents);
  }
  return messages;
}

/// Whether [message] is a notification that names no account.
bool _leavesBankOpen(SourceEvent message) =>
    message.channel == Channel.notification.name &&
    message.accountLast4 == null;

/// The accounts that [readings] of one payment name between them. Readings
/// that fit each other are joined: one with no bank or no account ending says
/// nothing against one that has it, and alone would fit any account. An open
/// bank gives way to a sure one. The one that says most speaks for the rest, a
/// message before a typed entry, and has the messages of all.
List<Reading> accountsOf(List<Reading> readings, Banks banks) {
  int weight(Reading r) =>
      (!banks.isBank(r.row.bank)
          ? 0
          : r.open
          ? 1
          : 4) +
      (r.row.accountLast4 == null ? 0 : 4) +
      (r.typed ? 0 : 2);
  bool fit(Reading a, Reading b) =>
      (!banks.isBank(a.row.bank) ||
          !banks.isBank(b.row.bank) ||
          a.open != b.open ||
          banks.sameBank(a.row.bank, b.row.bank)) &&
      (a.row.accountLast4 == null ||
          b.row.accountLast4 == null ||
          sameAccount(a.row.accountLast4, b.row.accountLast4));
  final accounts = <Reading>[];
  for (var w = 10; w >= 0; w--) {
    for (final r in readings.where((r) => weight(r) == w)) {
      final at = accounts.indexWhere((a) => fit(a, r));
      if (at < 0) {
        accounts.add(r);
        continue;
      }
      final (:row, :messages, :typed, :open) = accounts[at];
      final (ending, other) = (row.accountLast4 ?? '', r.row.accountLast4);
      final takesBank = !banks.isBank(row.bank) && banks.isBank(r.row.bank);
      accounts[at] = (
        row: row.copyWith(
          bank: takesBank ? r.row.bank : row.bank,
          // An ending may be masked to fewer digits: the longer says more.
          accountLast4: other != null && other.length > ending.length
              ? Value(other)
              : const Value.absent(),
        ),
        messages: [...messages, ...r.messages],
        typed: typed,
        open: takesBank ? r.open : open,
      );
    }
  }
  return accounts;
}

/// The payment [id] counts as: itself, or for a copy the one at the end of
/// its chain of links.
int rootOf(Map<int, int> copies, int id) {
  var at = id;
  while (copies[at] != null) {
    at = copies[at]!;
  }
  return at;
}

/// Every copy under [root], direct or not, each after the payment it is a copy
/// of: the order to unlink them in.
List<int> copiesUnder(Map<int, int> copies, int root) {
  int depth(int id) => copies[id] == null ? 0 : 1 + depth(copies[id]!);
  return [
    for (final copy in copies.keys)
      if (rootOf(copies, copy) == root) copy,
  ]..sort((a, b) => depth(a).compareTo(depth(b)));
}

Expression<bool> _isLink($UserDecisionsTable d, int copyId) =>
    d.txnId.equals(copyId) & d.kind.equals(decisionSamePayment);

/// Every link, and with them where each message belongs.
///
/// All messages of a payment are on the row it counts as. A link records those
/// that came to its copy itself, never those of the copy's own copies, so one
/// message is in one record at most, and one that no link records came to the
/// row it is on.
final class _Links {
  _Links(this._db, List<DecisionRow> rows)
    : _values = {for (final r in rows) r.txnId: _valueOf(r)} {
    typed = {
      for (final value in _values.values)
        if (value['typed'] == true) value['kept']! as int,
    };
  }

  static Future<_Links> read(FincyDatabase db) async =>
      _Links(db, await _linkRows(db));

  final FincyDatabase _db;
  final Map<int, Map<String, Object?>> _values;
  late final Set<int> typed;

  Map<int, int> get copies => {
    for (final copy in _values.keys) copy: keptOf(copy),
  };

  /// Whether the user typed in [id], a payment with copies: by the messages it
  /// holds for them it no longer looks so.
  bool isTyped(int id) => typed.contains(id);

  bool isCopy(int id) => _values.containsKey(id);

  int keptOf(int copy) => _values[copy]!['kept']! as int;

  List<int> copiesOf(int id) => [
    for (final MapEntry(key: copy, value: kept) in copies.entries)
      if (kept == id) copy,
  ];

  Set<int> recorded(int copy) => {
    ...(_values[copy]!['events']! as List).cast<int>(),
  };

  /// What linking [copy] wrote on the kept row: by column, the value before
  /// and the one written.
  Map<String, List<String?>> filled(int copy) => {
    for (final MapEntry(:key, :value)
        in (_values[copy]!['filled']! as Map<String, Object?>).entries)
      key: (value! as List).cast<String?>(),
  };

  /// [row] as it was before links filled its bank and account.
  TxnRow unfilled(TxnRow row) {
    var was = row;
    for (final copy in copiesOf(row.id)) {
      final filled = this.filled(copy);
      if (filled['bank'] case [
        final before?,
        final written,
      ] when row.bank == written) {
        was = was.copyWith(bank: before);
      }
      if (filled['accountLast4'] case [
        final before,
        final written,
      ] when row.accountLast4 == written) {
        was = was.copyWith(accountLast4: Value(before));
      }
    }
    return was;
  }

  /// The messages recorded for [id] and every copy under it.
  Set<int> brought(int id) => {
    if (isCopy(id)) ...recorded(id),
    for (final copy in copiesOf(id)) ...brought(copy),
  };

  /// The messages that came to [id] itself.
  Future<Set<int>> own(int id) async {
    if (isCopy(id)) return recorded(id);
    final held = await (_db.select(
      _db.txnEvents,
    )..where((e) => e.txnId.equals(id))).map((e) => e.eventId).get();
    return held.toSet().difference(brought(id));
  }

  /// The messages that go with [copy] though they came to a payment above it.
  /// A payment the user typed in has none of its own: what joined it belongs
  /// to its copies, so it goes with the last one that brought any. Until then,
  /// and for a copy that brought none, it stays.
  Future<Set<int>> joined(int copy) async {
    final kept = keptOf(copy);
    if (!isLastCarrier(copy)) return const {};
    return {...await own(kept), if (isCopy(kept)) ...await joined(kept)};
  }

  /// The copies of [id] that brought messages.
  Iterable<int> carriers(int id) =>
      copiesOf(id).where((c) => brought(c).isNotEmpty);

  /// Whether what came to a payment the user typed in goes with [copy].
  bool isLastCarrier(int copy) =>
      isTyped(keptOf(copy)) && carriers(keptOf(copy)).singleOrNull == copy;

  /// The credit hint that a message which joined [id], a payment the user typed
  /// in, said first. Messages store none, so the link of a carrier keeps it.
  String? saidHint(int id) => copiesOf(
    id,
  ).map((c) => _values[c]!['hint'] as String?).nonNulls.firstOrNull;

  Future<void> keepHint(int id, String? hint) async {
    final carrier = carriers(id).firstOrNull;
    if (hint == null || carrier == null || saidHint(id) != null) return;
    await change(carrier, {'hint': hint});
  }

  Future<void> change(int copy, Map<String, Object?> values) {
    final value = _values[copy] = {..._values[copy]!, ...values};
    return (_db.update(_db.userDecisions)..where((d) => _isLink(d, copy)))
        .write(UserDecisionsCompanion(value: Value(jsonEncode(value))));
  }

  /// Takes [copy] out, and [events] out of every other record.
  Future<void> remove(int copy, Set<int> events) async {
    final gone = _values.remove(copy)!;
    await keepHint(gone['kept']! as int, gone['hint'] as String?);
    for (final other in copies.keys) {
      final rest = recorded(other).difference(events);
      if (rest.length < recorded(other).length) {
        await change(other, {
          'events': [...rest],
        });
      }
    }
  }
}

/// Deletes for good every copy whose messages are all emails, when the user
/// asks for those to go: undo could otherwise count it again. Its emails stay
/// on the payment above, as for an email the app joined by itself, and so do
/// its own copies. A payment the user typed in is never deleted, and holds
/// emails only for a copy that is left.
///
/// What such a copy filled on a typed entry goes as on undo ([_refill]). The
/// answers copied from it stay: the user gave them for this payment.
Future<void> dropEmailCopies(FincyDatabase db, {required Banks banks}) async {
  final links = await _Links.read(db);
  final emails = {
    ...await (db.select(db.sourceEvents)
          ..where((e) => e.channel.equals(Channel.email.name)))
        .map((e) => e.id)
        .get(),
  };
  final gone = <int>[];
  for (final copy in links.copies.keys) {
    // What undo would give it, but for the messages of its own copies.
    final own = {...links.recorded(copy), ...await links.joined(copy)};
    if (links.isTyped(copy) || own.isEmpty || !emails.containsAll(own)) {
      continue;
    }
    gone.add(copy);
    final kept = links.keptOf(copy);
    final filled = links.filled(copy);
    var above = kept;
    for (final under in links.copiesOf(copy)) {
      // What the link wrote goes with the deleted row.
      await links.change(under, {
        'kept': kept,
        'filled': const <String, Object>{},
        'decisions': const <String, String>{},
        'lifted': null,
        'typed': links.isTyped(kept),
      });
    }
    await links.remove(copy, own);
    bool holds(int id) => !links.isTyped(id) || links.brought(id).isNotEmpty;
    while (!holds(above) && links.isCopy(above)) {
      above = links.keptOf(above);
    }
    if (links.isCopy(above)) {
      await links.change(above, {
        'events': [...links.recorded(above), ...own],
      });
    } else if (!holds(above)) {
      await (db.delete(db.txnEvents)..where((e) => e.eventId.isIn(own))).go();
    }
    // Any other payment keeps the emails, and with them what they say.
    if (links.isTyped(kept)) await _refill(db, links, kept, filled, banks);
  }
  await db.deleteTransactions(gone);
}

/// Links two readings of one payment: one row is kept, the other becomes its
/// copy, is skipped by every reader of `transactions`, and hands the kept row
/// its messages. The copy's decision records what [unlinkCopy] puts back.
///
/// A kept row whose bank is none (typed in, or told only by a payment app)
/// takes the copy's when that one is a bank. Bank and account ending are one
/// pair ([_fitsPair]).
///
/// Null, with nothing written, when both carry a split, a settle-up or a
/// clubbed group. Throws [ArgumentError] unless the two are different payments
/// of one amount and direction, neither a copy nor a cash part.
Future<({int keptId, int copyId})?> linkCopy(
  FincyDatabase db,
  int txnId,
  int otherId, {
  required Banks banks,
}) => db.transaction(() async {
  final ids = [txnId, otherId];
  final rows = {
    for (final r in await (db.select(
      db.transactions,
    )..where((t) => t.id.isIn(ids))).get())
      r.id: r,
  };
  final cash = await cashParts(db);
  final links = await _Links.read(db);
  final a = rows[txnId];
  final b = rows[otherId];
  if (txnId == otherId ||
      a == null ||
      b == null ||
      ids.any(cash.containsKey) ||
      ids.any(links.isCopy) ||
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
  // Part of the category it is copied with.
  final subcategory = (await chosenSubcategories(db, [copy]))[copy];
  final other = _knownOf(rows[copy]!, banks.isBank);
  final known = _knownOf(rows[kept]!, banks.isBank);
  final filled = {
    for (final MapEntry(:key, :value) in known.entries)
      if (value == null &&
          other[key] != null &&
          _fitsPair(known, other, key, banks))
        key: [if (key == 'bank') rows[kept]!.bank else null, other[key]],
  };
  // Those of its own copies are in their links.
  final brought = links.brought(copy);
  final moved = [
    for (final e in events)
      if (e.txnId == copy && !brought.contains(e.eventId)) e.eventId,
  ];
  final typed = links.isTyped(kept) || !events.any((e) => e.txnId == kept);

  await _write(db, kept, {
    for (final MapEntry(:key, :value) in filled.entries) key: value.last,
  });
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
  // second back, so an answer the user gives right after is never taken for it,
  // and further back while another link has that second.
  final taken = {
    for (final r in await _linkRows(db))
      r.decidedAt.millisecondsSinceEpoch ~/ 1000,
  };
  var stamp = DateTime.now().toUtc().subtract(const Duration(seconds: 1));
  while (taken.contains(stamp.millisecondsSinceEpoch ~/ 1000)) {
    stamp = stamp.subtract(const Duration(seconds: 1));
  }
  await db.batch(
    (batch) => batch.insertAll(db.userDecisions, [
      for (final MapEntry(key: kind, :value) in copied.entries)
        UserDecisionsCompanion.insert(
          txnId: kept,
          kind: kind,
          value: value,
          subcategory: Value.absentIfNull(
            kind == decisionCategory ? subcategory : null,
          ),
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
          if (typed) 'typed': true,
        }),
        decidedAt: stamp,
      ),
    ]),
  );
  return (keptId: kept, copyId: copy);
});

/// Undoes [linkCopy]: the copy gets back its messages, with those of its own
/// copies and what joined a typed kept payment for it ([_Links.joined]). What
/// linking wrote on the kept row goes while it is unchanged and nothing else
/// says the same ([_refill]), and a "not a payment" it lifted comes back.
/// Throws [ArgumentError] unless [copyId] is a copy.
Future<void> unlinkCopy(FincyDatabase db, int copyId, {required Banks banks}) =>
    db.transaction(() async {
      final link = await (db.select(
        db.userDecisions,
      )..where((d) => _isLink(d, copyId))).getSingleOrNull();
      if (link == null) {
        throw ArgumentError.value(copyId, 'copyId', 'not a copy');
      }
      final undo = _valueOf(link);
      final links = await _Links.read(db);
      final kept = links.keptOf(copyId);
      final filled = links.filled(copyId);
      final joined = await links.joined(copyId);
      final last = links.isLastCarrier(copyId);
      await (db.update(db.txnEvents)..where(
            // The kept payment may have become a copy since: they moved on.
            (e) =>
                e.txnId.equals(rootOf(links.copies, kept)) &
                e.eventId.isIn({...links.brought(copyId), ...joined}),
          ))
          .write(TxnEventsCompanion(txnId: Value(copyId)));
      await links.remove(copyId, joined);
      // As ingest does when a message joins a row that lacks what it says.
      // Those that say both first, so the pair comes from one of them.
      final told = (await _toldBy(db, joined, banks.isBank))
        ..sort((a, b) => _saysPair(b) - _saysPair(a));
      if (last) {
        final hint = undo['hint'] as String?;
        told.add({'creditHint': hint});
        if (links.isTyped(copyId)) await links.keepHint(copyId, hint);
        // An alert held beside the typed payment is held beside this one now.
        await (db.update(
          db.sourceEvents,
        )..where((e) => e.reason.equals('$twinReasonPrefix$kept'))).write(
          SourceEventsCompanion(reason: Value('$twinReasonPrefix$copyId')),
        );
      }
      for (final said in told) {
        await _fill(db, links, copyId, said, banks, sure: _saysPair(said) == 1);
      }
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
      await _refill(db, links, kept, filled, banks);
      await (db.delete(
        db.userDecisions,
      )..where((d) => _isLink(d, copyId))).go();
    });

/// Judges again what links wrote on row [id], after a link to it that wrote
/// [gone] was taken out. A written value stays while a linked copy has it or a
/// message of the payment says it; else the row takes what one of those has
/// instead, as if the link had never been; else the value before returns. The
/// link that backs the value records it, so that its own undo takes it back.
/// A value changed since is left alone. The payments above [id] may have the
/// value from it, so they are judged next.
Future<void> _refill(
  FincyDatabase db,
  _Links links,
  int id,
  Map<String, List<String?>> gone,
  Banks banks,
) async {
  final isBank = banks.isBank;
  final row = _knownOf(await db.transactionById(id), isBank);
  final copies = {
    for (final copy in links.copiesOf(id))
      copy: _knownOf(await db.transactionById(copy), isBank),
  };
  final records = {for (final copy in copies.keys) copy: links.filled(copy)};
  // What joined a typed payment goes with the last copy that has messages.
  final carrier = links.isTyped(id) ? links.carriers(id).firstOrNull : null;
  // What the messages say, each with the copy it goes with on undo.
  final told = [
    for (final t in await _toldBy(db, await links.own(id), isBank))
      (carrier, t),
    (carrier, {'creditHint': links.saidHint(id)}),
    for (final copy in copies.keys)
      for (final t in await _toldBy(db, links.brought(copy), isBank)) (copy, t),
  ];
  final restored = <String, String?>{};
  final fills = [
    (null, gone),
    for (final copy in copies.keys) (copy, {...records[copy]!}),
  ];
  // [row] as judged so far: a bank and account that links wrote are open until
  // judged, so that the pair comes from readings that go together.
  final judged = {...row};
  for (final (_, filled) in fills) {
    for (final key in const ['bank', 'accountLast4']) {
      if (filled[key] case [_, final written] when row[key] == written) {
        judged[key] = null;
      }
    }
  }
  // The account of the reading the bank is from, when it names one: the pair
  // is taken from one reading.
  String? ending;
  // Column by column, the bank first: the account has to fit it.
  for (final key in row.keys) {
    for (final (from, filled) in fills) {
      final wrote = filled[key];
      if (wrote == null || row[key] != wrote.last) continue;
      final [before, written] = wrote;
      final known =
          [
            for (final copy in [?from, ...copies.keys]) (copy, copies[copy]!),
            ...told,
          ].where(
            (k) =>
                k.$2[key] != null &&
                _fitsPair(judged, k.$2, key, banks) &&
                (key != 'accountLast4' ||
                    ending == null ||
                    k.$2[key] == ending),
          );
      // The link that has the record keeps it while it can.
      final same = [
        for (final keeps in const [true, false])
          for (final k in known)
            if (k.$2[key] == written && (from != null && k.$1 == from) == keeps)
              k,
      ];
      // A bank that goes with the account the row has, before another.
      final backing =
          same.where((k) => _fitsPair(row, k.$2, key, banks)).firstOrNull ??
          same.firstOrNull ??
          known.firstOrNull;
      if (key == 'bank') ending = backing?.$2['accountLast4'];
      final holder = backing?.$1;
      final value = backing == null ? before : backing.$2[key];
      judged[key] = key == 'bank' ? _bankOrNull(value, isBank) : value;
      if (holder == from && value == written) continue;
      if (value != written) restored[key] = value;
      records[from]?.remove(key);
      records[holder]?[key] = [before, value];
    }
  }
  await _write(db, id, restored);
  for (final MapEntry(key: copy, value: filled) in records.entries) {
    await links.change(copy, {'filled': filled});
  }
  if (links.isCopy(id)) {
    await _refill(db, links, links.keptOf(id), const {}, banks);
  }
}

/// What each of the messages [events] says.
Future<List<Map<String, String?>>> _toldBy(
  FincyDatabase db,
  Set<int> events,
  bool Function(String bank) isBank,
) => (db.select(db.sourceEvents)..where((e) => e.id.isIn(events)))
    .map(
      (e) => {
        'counterparty': e.counterparty,
        'upiId': e.upiId,
        'reference': e.reference,
        'accountLast4': e.accountLast4,
        'bank': _bankOrNull(e.bank, isBank),
      },
    )
    .get();

String? _bankOrNull(String? bank, bool Function(String bank) isBank) =>
    bank != null && isBank(bank) ? bank : null;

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

/// The columns of [row] a copy can fill when the kept row has none. A bank
/// that is typed in or a payment app's name is none ([isBank]). The bank comes
/// first, so that what fills column by column judges the account against it.
Map<String, String?> _knownOf(TxnRow row, bool Function(String bank) isBank) =>
    {
      'bank': _bankOrNull(row.bank, isBank),
      'counterparty': row.counterparty,
      'upiId': row.upiId,
      'reference': row.reference,
      'accountLast4': row.accountLast4,
      'creditHint': row.creditHint,
    };

int _saysPair(Map<String, String?> reading) =>
    reading['bank'] != null && reading['accountLast4'] != null ? 1 : 0;

/// Whether [reading] may give [row] its [key] and leave the bank and the
/// account ending one account: no ending from another bank, and no bank from a
/// reading with another ending. Both name a bank only when it is one.
bool _fitsPair(
  Map<String, String?> row,
  Map<String, String?> reading,
  String key,
  Banks banks,
) {
  final (bank, account) = (row['bank'], row['accountLast4']);
  final (other, ending) = (reading['bank'], reading['accountLast4']);
  return switch (key) {
    'bank' => account == null || ending == null || sameAccount(account, ending),
    'accountLast4' =>
      bank == null || other == null || banks.sameBank(bank, other),
    _ => true,
  };
}

/// Fills payment [id] from a message that joins it, by the rules of links: only
/// what it lacks, the bank and the account as one pair. [said] is what the
/// message says, by column; when it is [sure] of its bank, an open one gives
/// way to it.
///
/// Only for a payment with copies that the user typed in, or whose account is
/// not the message's, which joined by a copy's. False, with nothing written,
/// for any other: the message fills it as if there were no link.
Future<bool> fillLinked(
  FincyDatabase db,
  int id,
  Map<String, String?> said,
  Banks banks, {
  required bool sure,
}) async {
  final links = await _Links.read(db);
  if (links.copiesOf(id).isEmpty) return false;
  final has = _knownOf(await db.transactionById(id), banks.isBank);
  final known = {...said, 'bank': _bankOrNull(said['bank'], banks.isBank)};
  if (!links.isTyped(id) &&
      _fitsPair(has, known, 'bank', banks) &&
      _fitsPair(has, known, 'accountLast4', banks)) {
    return false;
  }
  await _fill(db, links, id, known, banks, sure: sure);
  return true;
}

/// Gives row [id] what it lacks of [said]. What a payment the user typed in
/// gets is recorded in the link of a copy that has messages, so that undo
/// takes it back when the message goes with that copy ([_Links.joined]).
Future<void> _fill(
  FincyDatabase db,
  _Links links,
  int id,
  Map<String, String?> said,
  Banks banks, {
  required bool sure,
}) async {
  final row = await db.transactionById(id);
  final has = _knownOf(row, banks.isBank);
  if (sure && await _hasOpenBank(db, links, row, banks)) has['bank'] = null;
  final takes = <String, String?>{};
  for (final key in has.keys) {
    if (has[key] == null &&
        said[key] != null &&
        _fitsPair(has, said, key, banks)) {
      takes[key] = has[key] = said[key];
    }
  }
  await _write(db, id, takes);
  if (!links.isTyped(id)) return;
  final copies = links.copiesOf(id);
  for (final MapEntry(:key, :value) in takes.entries) {
    var copy = links.carriers(id).first;
    var before = key == 'bank' ? row.bank : null;
    // The bank of an alert came by a link, whose record then goes on.
    for (final c in copies) {
      if (links.filled(c)[key] case [
        final was,
        final wrote,
      ] when wrote == before) {
        (copy, before) = (c, was);
        break;
      }
    }
    await links.change(copy, {
      'filled': {
        ...links.filled(copy),
        key: [before, value],
      },
    });
  }
}

/// Whether only bank apps' alerts with no account name the bank of [row]: they
/// may have paid from another. One the user typed is not open.
Future<bool> _hasOpenBank(
  FincyDatabase db,
  _Links links,
  TxnRow row,
  Banks banks,
) async {
  if (links.isTyped(row.id) && banks.isBank(links.unfilled(row).bank)) {
    return false;
  }
  final held = (await messagesOf(db, [row.id]))[row.id] ?? const {};
  final named = held.values.where(
    (e) => e.bank != null && banks.sameBank(e.bank!, row.bank),
  );
  return named.isNotEmpty && named.every(_leavesBankOpen);
}

/// A message that says [hint] joined payment [txnId]: undo of a link that
/// filled a hint there leaves the message's, since messages keep none to tell
/// of it later. The first one said stays, as at ingest. What joins a typed
/// payment is its copies', not its own, and so is the hint.
Future<void> keepSaidHint(FincyDatabase db, int txnId, String hint) async {
  final links = await _Links.read(db);
  if (links.isTyped(txnId)) return links.keepHint(txnId, hint);
  for (final copy in links.copiesOf(txnId)) {
    final filled = links.filled(copy);
    final wrote = filled['creditHint'];
    if (wrote != null && wrote.first == null) {
      filled['creditHint'] = [hint, wrote.last];
      await links.change(copy, {'filled': filled});
    }
  }
}

/// Writes the columns that [values] names, of the [_knownOf] ones, onto row
/// [id].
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
