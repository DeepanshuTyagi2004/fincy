import 'dart:async';
import 'dart:convert';
import 'package:drift/drift.dart';

import '../domain/transaction.dart';
import '../ingest/channel.dart';
import '../pipeline/same_payment.dart';
import 'tables.dart';

part 'database.g.dart';

/// Lowest SMS `_id` the backfill has reached (it walks newest to oldest).
const smsBackfillLow = 'smsBackfillLow';

/// Highest SMS `_id` seen by catch-up.
const smsCatchupHigh = 'smsCatchupHigh';

/// Received time (epoch ms) of the inbox row [smsCatchupHigh] points at, as
/// the last finished catch-up saw it. With the id it tells "nothing new".
const smsCatchupHighAt = 'smsCatchupHighAt';

/// 1 once the backfill has reached the oldest message.
const smsBackfillDone = 'smsBackfillDone';

/// The `reason` of a parsed event that fits two or more payments already
/// held: its row stays apart and is unsure.
const ambiguousReason = 'ambiguous';

/// Parser bundle version the last full classification pass used.
const bundleVersionScanned = 'bundleVersionScanned';

/// The bundle version that last read the whole linked mailbox window.
const emailBundleScanned = 'emailBundleScanned';

/// Set once the categories of hand-added entries an older version kept as
/// rules on their labels are the entries' own (see `keepManualCategories`).
const manualCategoriesKept = 'manualCategoriesKept';

/// Set once self-transfer pairs stored before names were compared (#208) have
/// been classified again.
const pairNamesChecked = 'pairNamesChecked';

/// Set once splits stored before cash entries existed have theirs (#203).
const cashPartsAdded = 'cashPartsAdded';

/// Set once payments classified before subcategories existed have been
/// classified again, so a known merchant's earlier ones get theirs.
const subcategoriesFilled = 'subcategoriesFilled';

/// The `toEventId` of the newest balance gap the user has been told about;
/// [balanceGapNotifiedAt] is its time. A gap is newer by (time, id), the order
/// `reduce` uses, never by id alone.
const balanceGapNotified = 'balanceGapNotified';
const balanceGapNotifiedAt = 'balanceGapNotifiedAt';

/// UTC millis of the first balance gap read on this phone: a gap counts only
/// when its later message arrived at or after it (#201).
const balanceGapsSince = 'balanceGapsSince';

/// The `toEventId` of the newest balance gap shown so far, with its time in
/// [balanceGapFloorAt]: older gaps stay hidden once a newer one has been shown
/// (#201).
const balanceGapFloor = 'balanceGapFloor';
const balanceGapFloorAt = 'balanceGapFloorAt';

/// When the classifier last ran over the ledger.
const classifiedAt = 'classifiedAt';

/// `user_decisions.kind` on a copy of another payment (the same payment read
/// twice); the value is JSON naming the kept row (see `linkCopy`).
const decisionSamePayment = 'samePayment';

/// `ingest_stats.kind` prefix of the per-sender unread counters.
const unreadPrefix = 'unread:';

/// The class of a row: the classifier's, else the one ingest stored.
LedgerClass effectiveClassOf(TxnRow row, ClassRow? cls) =>
    LedgerClass.values.byName(cls?.ledgerClass ?? row.ledgerClass);

/// The amount that counts for [row]: the net of its clubbed group when it
/// anchors one, else its own.
int effectiveAmountOf(TxnRow row, ClassRow? cls) =>
    cls?.effectiveAmountPaise ?? row.amountPaise;

/// The channels and templates of one transaction's events.
typedef EventKinds = ({
  Set<Channel> channels,
  List<String?> templateIds,
  // The packages, times and payees of its notifications.
  List<({String app, DateTime at, String? name, String? upi})> notified,
  // The channels and times of its SMS and emails.
  List<({Channel channel, DateTime at})> messaged,
  // The row it was held as a possible twin of, while only apps tell of it.
  int? twinOf,
  // Every message of it is a notification that names no account.
  bool open,
});

/// The `reason` of a generic reading of a `strict` source that is not plainly
/// one completed alert.
const unclearReason = 'unclear';

/// Followed by a transaction id: the event's row is held as a possible twin of
/// that counted row (see `matchAcrossChannels`).
const twinReasonPrefix = 'twin:';

@DriftDatabase(
  tables: [
    SourceEvents,
    Transactions,
    TxnEvents,
    IngestStats,
    Cursors,
    Budgets,
    CategoryRules,
    TxnClassification,
    UserDecisions,
    PatternCandidates,
    ScanIntents,
    TipDismissals,
    EmailSenders,
    TxnGroups,
    TxnGroupMembers,
    CustomCategories,
    SeenEmails,
    QuestionSnoozes,
    PaymentPrompts,
    BalanceGapDismissals,
    CustomSubcategories,
    CustomBudgets,
  ],
)
class FincyDatabase extends _$FincyDatabase {
  FincyDatabase(super.e);

  @override
  int get schemaVersion => 16;

  static const _inTransaction = #fincyInTransaction;

  @override
  Future<T> transaction<T>(
    Future<T> Function() action, {
    bool requireNew = false,
  }) => super.transaction(
    () => runZoned(action, zoneValues: {_inTransaction: true}),
    requireNew: requireNew,
  );

  /// True in code running inside [transaction].
  bool get inTransaction => Zone.current[_inTransaction] == true;

  /// Two numbers that change with the data: rows written on this connection
  /// (SQLite's `total_changes`, raw statements included) and commits made on
  /// other connections (`data_version`). Equal values mean nothing was written
  /// between the two reads. It holds for one connection only, so the executor
  /// must not spread reads over a pool.
  Future<(int, int)> stateVersion() async {
    final row = await customSelect(
      'SELECT total_changes() AS own, data_version AS other '
      'FROM pragma_data_version',
    ).getSingle();
    return (row.read<int>('own'), row.read<int>('other'));
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // One transaction, with the version in it: an upgrade the app did not
    // finish leaves the old database, never a half-upgraded one whose steps
    // fail when they run again.
    onUpgrade: (m, from, to) => transaction(() async {
      if (from < 2) await m.createTable(cursors);
      if (from < 3) {
        await m.createTable(budgets);
        // The v3 shape, for the same reason as the v4 one below: v15 adds
        // `subcategory`.
        await m.database.customStatement(
          'CREATE TABLE "category_rules" ('
          '"pattern" TEXT NOT NULL, "category" TEXT NOT NULL, '
          '"source" TEXT NOT NULL, PRIMARY KEY ("pattern"))',
        );
      }
      if (from < 4) {
        // The v4 shape: the later columns are added by the v8 and v15 steps
        // below, and `createTable` would already include them.
        await m.database.customStatement(
          'CREATE TABLE "txn_classification" ('
          '"txn_id" INTEGER NOT NULL, "ledger_class" TEXT NOT NULL, '
          '"category" TEXT NOT NULL, "category_source" TEXT NOT NULL, '
          '"merchant_id" TEXT NULL, "pattern_id" TEXT NULL, '
          '"transfer_kind" TEXT NULL, "linked_txn_id" INTEGER NULL, '
          '"unsure" INTEGER NOT NULL CHECK ("unsure" IN (0, 1)), '
          'PRIMARY KEY ("txn_id"))',
        );
        await m.database.customStatement(
          'CREATE TABLE "user_decisions" ('
          '"txn_id" INTEGER NOT NULL, "kind" TEXT NOT NULL, '
          '"value" TEXT NOT NULL, "decided_at" INTEGER NOT NULL, '
          'PRIMARY KEY ("txn_id", "kind"))',
        );
        await m.createTable(patternCandidates);
      }
      if (from < 5) await m.createTable(scanIntents);
      if (from < 6) await m.createTable(tipDismissals);
      // `to >= 7`: a test migrates to an older version, and a column added
      // here would then make the schema check fail.
      if (from < 7 && to >= 7) {
        await m.addColumn(sourceEvents, sourceEvents.channel);
        await m.addColumn(sourceEvents, sourceEvents.externalId);
        await m.createIndex(sourceEventsChannelExternal);
        await m.createTable(emailSenders);
      }
      if (from < 8 && to >= 8) {
        await m.addColumn(txnClassification, txnClassification.groupId);
        await m.addColumn(txnClassification, txnClassification.groupRole);
        await m.addColumn(
          txnClassification,
          txnClassification.effectiveAmountPaise,
        );
        await m.addColumn(
          txnClassification,
          txnClassification.effectiveDirection,
        );
        await m.createTable(txnGroups);
        await m.createIndex(txnGroupsMemberKey);
        await m.createTable(txnGroupMembers);
      }
      if (from < 9 && to >= 9) await m.createTable(customCategories);
      if (from < 10 && to >= 10) await m.createTable(seenEmails);
      if (from < 11 && to >= 11) await m.createTable(questionSnoozes);
      if (from < 12 && to >= 12) await m.createTable(paymentPrompts);
      if (from < 13 && to >= 13) {
        await m.addColumn(transactions, transactions.creditHint);
      }
      if (from < 14 && to >= 14) {
        await m.addColumn(sourceEvents, sourceEvents.balancePaise);
        await m.createTable(balanceGapDismissals);
      }
      if (from < 15 && to >= 15) {
        await m.addColumn(txnClassification, txnClassification.subcategory);
        await m.addColumn(categoryRules, categoryRules.subcategory);
        await m.addColumn(userDecisions, userDecisions.subcategory);
        await m.createTable(customSubcategories);
      }
      if (from < 16 && to >= 16) await m.createTable(customBudgets);
      await customStatement('PRAGMA user_version = $to');
    }),
  );

  Future<int?> cursor(String name) async {
    final row = await (select(
      cursors,
    )..where((c) => c.name.equals(name))).getSingleOrNull();
    return row?.value;
  }

  /// Sets [name] only when it has no value yet.
  Future<void> setCursorIfAbsent(String name, int value) => customInsert(
    'INSERT OR IGNORE INTO cursors (name, value) VALUES (?, ?)',
    variables: [Variable<String>(name), Variable<int>(value)],
    updates: {cursors},
  );

  /// A cursor row that exists while a quick classify has not been followed by
  /// a full one, so it survives the process that owed it.
  static const _fullClassifyPending = 'full_classify_pending';

  Future<void> markFullClassifyPending() => setCursor(_fullClassifyPending, 1);

  Future<bool> fullClassifyPending() async =>
      await cursor(_fullClassifyPending) != null;

  Future<void> clearFullClassifyPending() =>
      (delete(cursors)..where((c) => c.name.equals(_fullClassifyPending))).go();

  Future<void> setCursor(String name, int value) => into(cursors).insert(
    CursorsCompanion.insert(name: name, value: value),
    mode: InsertMode.insertOrReplace,
  );

  /// Keeps the smaller of the stored value and [value]; no branch in Dart, so
  /// a stale write can never move the cursor back up.
  Future<void> setCursorIfLower(String name, int value) =>
      _setCursorKeeping('MIN', name, value);

  /// Keeps the larger of the stored value and [value].
  Future<void> setCursorIfHigher(String name, int value) =>
      _setCursorKeeping('MAX', name, value);

  Future<void> _setCursorKeeping(String fn, String name, int value) =>
      customInsert(
        'INSERT INTO cursors (name, value) VALUES (?, ?) '
        'ON CONFLICT(name) DO UPDATE SET value = $fn(value, excluded.value)',
        variables: [Variable<String>(name), Variable<int>(value)],
        updates: {cursors},
      );

  /// The stored event for the inbox row ([inboxId], [receivedAt]), or one with
  /// the same [fingerprint] within [window] of [receivedAt]; null if the
  /// message is new. The id alone is not an identity: Android reuses the id of
  /// a deleted newest message, and the reused id carries a new date. Two
  /// indexed lookups, not one OR query.
  Future<SourceEvent?> duplicateOf({
    required int? inboxId,
    required String fingerprint,
    required DateTime receivedAt,
    required Duration window,
  }) async {
    if (inboxId != null) {
      final sameInbox =
          await (select(sourceEvents)
                ..where(
                  (e) =>
                      e.inboxId.equals(inboxId) &
                      e.receivedAt.equals(receivedAt),
                )
                ..limit(1))
              .getSingleOrNull();
      if (sameInbox != null) return sameInbox;
    }
    return (select(sourceEvents)
          ..where(
            (e) =>
                e.fingerprint.equals(fingerprint) &
                e.receivedAt.isBetweenValues(
                  receivedAt.subtract(window),
                  receivedAt.add(window),
                ),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  /// True if some transaction has no `txn_classification` row, as after an
  /// import that was cancelled before it classified.
  Future<bool> hasUnclassified() async {
    final row = await customSelect(
      'SELECT EXISTS(SELECT 1 FROM transactions t '
      'LEFT JOIN txn_classification c ON c.txn_id = t.id '
      // A copy is never classified.
      'WHERE c.txn_id IS NULL AND NOT EXISTS (SELECT 1 FROM user_decisions d '
      "WHERE d.txn_id = t.id AND d.kind = '$decisionSamePayment')) AS missing",
      readsFrom: {transactions, txnClassification, userDecisions},
    ).getSingle();
    return row.read<int>('missing') == 1;
  }

  /// True if some stored verdict is one leg of a self-transfer pair.
  Future<bool> hasTransferPairs() async {
    final row = await customSelect(
      'SELECT EXISTS(SELECT 1 FROM txn_classification '
      "WHERE transfer_kind = 'pair') AS paired",
      readsFrom: {txnClassification},
    ).getSingle();
    return row.read<int>('paired') == 1;
  }

  /// A pattern saved before its payment ids were kept (#130): the next open
  /// classifies once so every pattern card can list its payments.
  Future<bool> hasPatternsWithoutIds() async {
    final row = await customSelect(
      "SELECT EXISTS(SELECT 1 FROM pattern_candidates "
      "WHERE facts_json NOT LIKE '%\"txnIds\"%') AS missing",
      readsFrom: {patternCandidates},
    ).getSingle();
    return row.read<int>('missing') == 1;
  }

  /// Gives every pattern still without payment ids an empty list, so a row
  /// the detectors no longer find does not trigger a classify on every open.
  Future<void> markPatternsWithoutIds() async {
    final rows = await (select(
      patternCandidates,
    )..where((p) => p.factsJson.like('%"txnIds"%').not())).get();
    for (final row in rows) {
      final facts = jsonDecode(row.factsJson) as Map<String, Object?>;
      await (update(
        patternCandidates,
      )..where((p) => p.id.equals(row.id))).write(
        PatternCandidatesCompanion(
          factsJson: Value(jsonEncode({...facts, 'txnIds': <int>[]})),
        ),
      );
    }
  }

  /// Transactions already linked to an event carrying [reference].
  Future<List<TxnRow>> transactionsWithReference(String reference) {
    final query = select(transactions).join([
      innerJoin(txnEvents, txnEvents.txnId.equalsExp(transactions.id)),
      innerJoin(sourceEvents, sourceEvents.id.equalsExp(txnEvents.eventId)),
    ])..where(sourceEvents.reference.equals(reference));
    return query.map((row) => row.readTable(transactions)).get();
  }

  /// Holds for every row the user has not linked as a copy of another.
  Expression<bool> get notACopy => transactions.id.isNotInQuery(
    selectOnly(userDecisions)
      ..addColumns([userDecisions.txnId])
      ..where(userDecisions.kind.equals(decisionSamePayment)),
  );

  /// [hits] with every copy replaced by the payment it counts as, once each.
  /// The payment carries whichever time is nearest [at], its own (when it is
  /// a hit) or a copy's, so a later message near either one joins it.
  Future<List<TxnRow>> _asKept(List<TxnRow> hits, DateTime at) async {
    if (hits.isEmpty) return hits;
    final copies = await sameCopies(this);
    Duration off(DateTime time) => time.difference(at).abs();
    final times = <int, DateTime>{};
    for (final r in hits) {
      final root = rootOf(copies, r.id);
      final held = times[root];
      if (held == null || off(r.occurredAt) < off(held)) {
        times[root] = r.occurredAt;
      }
    }
    final own = {for (final r in hits) r.id: r};
    return [
      for (final MapEntry(key: id, value: time) in times.entries)
        (own[id] ?? await transactionById(id)).copyWith(occurredAt: time),
    ];
  }

  /// Transactions of [bank] with the same amount and direction within
  /// [window] of [at]. A copy is given as its kept row (see [_asKept]).
  Future<List<TxnRow>> transactionsNear({
    required String bank,
    required int amountPaise,
    required String direction,
    required DateTime at,
    required Duration window,
  }) async => _asKept(
    await (select(transactions)..where(
          (t) =>
              t.bank.equals(bank) &
              t.amountPaise.equals(amountPaise) &
              t.direction.equals(direction) &
              t.occurredAt.isBetweenValues(at.subtract(window), at.add(window)),
        ))
        .get(),
    at,
  );

  /// The event of [channel] stored under [externalId], or null.
  Future<SourceEvent?> eventByExternalId(String channel, String externalId) =>
      (select(sourceEvents)
            ..where(
              (e) =>
                  e.channel.equals(channel) & e.externalId.equals(externalId),
            )
            ..limit(1))
          .getSingleOrNull();

  /// Transactions with the same amount and direction within [window] of [at],
  /// whatever their bank. A copy is given as its kept row (see [_asKept]).
  Future<List<TxnRow>> transactionsNearAnyBank({
    required int amountPaise,
    required String direction,
    required DateTime at,
    required Duration window,
  }) async => _asKept(
    await (select(transactions)..where(
          (t) =>
              t.amountPaise.equals(amountPaise) &
              t.direction.equals(direction) &
              t.occurredAt.isBetweenValues(at.subtract(window), at.add(window)),
        ))
        .get(),
    at,
  );

  /// Transactions with a statement event, the same amount and direction
  /// within [window] of [at], whatever their bank.
  Future<List<TxnRow>> statementTransactionsNear({
    required int amountPaise,
    required String direction,
    required DateTime at,
    required Duration window,
  }) async {
    final query =
        select(transactions).join([
          innerJoin(txnEvents, txnEvents.txnId.equalsExp(transactions.id)),
          innerJoin(sourceEvents, sourceEvents.id.equalsExp(txnEvents.eventId)),
        ])..where(
          sourceEvents.channel.equals(Channel.statement.name) &
              transactions.amountPaise.equals(amountPaise) &
              transactions.direction.equals(direction) &
              transactions.occurredAt.isBetweenValues(
                at.subtract(window),
                at.add(window),
              ),
        );
    return {
      for (final r in await query.get())
        r.readTable(transactions).id: r.readTable(transactions),
    }.values.toList();
  }

  Future<TxnRow> transactionById(int id) =>
      (select(transactions)..where((t) => t.id.equals(id))).getSingle();

  /// The channels of the events linked to [txnId].
  Future<Set<Channel>> channelsOf(int txnId) async {
    final query = select(sourceEvents).join([
      innerJoin(txnEvents, txnEvents.eventId.equalsExp(sourceEvents.id)),
    ])..where(txnEvents.txnId.equals(txnId));
    return {
      for (final row in await query.get())
        Channel.values.byName(row.read(sourceEvents.channel)!),
    };
  }

  /// The channels and templates of the events of each of [txnIds] that has
  /// any, in one query: a look-up for every row of a busy day is slow.
  Future<Map<int, EventKinds>> eventKindsOf(Iterable<int> txnIds) async {
    if (txnIds.isEmpty) return const {};
    final query =
        selectOnly(txnEvents).join([
            innerJoin(
              sourceEvents,
              sourceEvents.id.equalsExp(txnEvents.eventId),
            ),
          ])
          ..addColumns([
            txnEvents.txnId,
            sourceEvents.channel,
            sourceEvents.templateId,
            sourceEvents.sender,
            sourceEvents.receivedAt,
            sourceEvents.accountLast4,
            sourceEvents.counterparty,
            sourceEvents.upiId,
            sourceEvents.reason,
          ])
          ..where(txnEvents.txnId.isIn(txnIds));
    final byTxn = <int, EventKinds>{};
    for (final row in await query.get()) {
      final id = row.read(txnEvents.txnId)!;
      final channel = Channel.values.byName(row.read(sourceEvents.channel)!);
      final held =
          byTxn[id] ??
          (
            channels: {},
            templateIds: [],
            notified: [],
            messaged: [],
            twinOf: null,
            open: true,
          );
      held.channels.add(channel);
      held.templateIds.add(row.read(sourceEvents.templateId));
      if (channel == Channel.notification) {
        held.notified.add((
          app: row.read(sourceEvents.sender)!,
          at: row.read(sourceEvents.receivedAt)!,
          name: row.read(sourceEvents.counterparty),
          upi: row.read(sourceEvents.upiId),
        ));
      } else if (channel == Channel.sms || channel == Channel.email) {
        held.messaged.add((
          channel: channel,
          at: row.read(sourceEvents.receivedAt)!,
        ));
      }
      byTxn[id] = (
        channels: held.channels,
        templateIds: held.templateIds,
        notified: held.notified,
        messaged: held.messaged,
        twinOf: held.twinOf ?? _twinOf(row.read(sourceEvents.reason)),
        open:
            held.open &&
            channel == Channel.notification &&
            row.read(sourceEvents.accountLast4) == null,
      );
    }
    return byTxn;
  }

  /// The channels of the events of every transaction that has any, of [only]
  /// when given. Reads just the two columns it needs.
  Future<Map<int, Set<Channel>>> channelsByTxn([Iterable<int>? only]) async {
    final query = selectOnly(txnEvents).join([
      innerJoin(sourceEvents, sourceEvents.id.equalsExp(txnEvents.eventId)),
    ])..addColumns([txnEvents.txnId, sourceEvents.channel]);
    if (only != null) query.where(txnEvents.txnId.isIn(only));
    final byTxn = <int, Set<Channel>>{};
    for (final row in await query.get()) {
      byTxn
          .putIfAbsent(row.read(txnEvents.txnId)!, () => {})
          .add(Channel.values.byName(row.read(sourceEvents.channel)!));
    }
    return byTxn;
  }

  /// Ids of the transactions that have events and only email ones.
  Future<List<int>> emailOnlyTransactionIds() async => [
    for (final entry in (await channelsByTxn()).entries)
      if (entry.value.every((c) => c == Channel.email)) entry.key,
  ];

  /// Deletes the email events that no transaction uses, and forgets the ids
  /// of mail read as no payment, so a relink reads all of it again.
  Future<void> deleteUnusedEmailEvents() async {
    await clearSeenEmails();
    final used = selectOnly(txnEvents)..addColumns([txnEvents.eventId]);
    await (delete(sourceEvents)..where(
          (e) => e.channel.equals(Channel.email.name) & e.id.isNotInQuery(used),
        ))
        .go();
  }

  /// Whether one message alone describes transaction [txnId] and the user has
  /// neither decided anything about it nor has it in a group. A payment with a
  /// copy never is: the copy's message is linked to it.
  Future<bool> isUntouchedSingle(int txnId) async {
    final row = await customSelect(
      'SELECT (SELECT COUNT(*) FROM txn_events WHERE txn_id = ?1) = 1 '
      'AND NOT EXISTS (SELECT 1 FROM user_decisions WHERE txn_id = ?1) '
      'AND NOT EXISTS (SELECT 1 FROM txn_group_members WHERE txn_id = ?1) '
      'AND NOT EXISTS (SELECT 1 FROM user_decisions '
      "WHERE kind = '$decisionSamePayment' "
      "AND json_extract(value, '\$.kept') = ?1) "
      'AS ok',
      variables: [Variable(txnId)],
      readsFrom: {txnEvents, userDecisions, txnGroupMembers},
    ).getSingle();
    return row.read<int>('ok') == 1;
  }

  /// Whether a payment alert was ever shown or answered for [txnId].
  Future<bool> hasPrompt(int txnId) async =>
      await (select(
        paymentPrompts,
      )..where((p) => p.txnId.equals(txnId))).getSingleOrNull() !=
      null;

  /// Moves the message of transaction [txnId] to transaction [into] and
  /// deletes [txnId], if it [isUntouchedSingle].
  Future<void> joinIfUntouched(int txnId, {required int into}) async {
    if (!await isUntouchedSingle(txnId)) return;
    await (update(txnEvents)..where((l) => l.txnId.equals(txnId))).write(
      TxnEventsCompanion(txnId: Value(into)),
    );
    await deleteTransactions([txnId]);
  }

  /// Detaches event [eventId] from its transaction; both rows stay.
  Future<void> unlinkEvent(int eventId) =>
      (delete(txnEvents)..where((l) => l.eventId.equals(eventId))).go();

  /// Whether any payment has a user decision of [kind].
  Future<bool> hasDecisionOfKind(String kind) async =>
      await (select(userDecisions)
            ..where((d) => d.kind.equals(kind))
            ..limit(1))
          .getSingleOrNull() !=
      null;

  /// Deletes [ids] with their events, classification, decisions and scan
  /// match. An event is only deleted with the transaction it belongs to. The
  /// copies of a deleted payment, and theirs, go with it.
  Future<void> deleteTransactions(List<int> deleted) async {
    final copies = await sameCopies(this);
    bool goes(int? id) =>
        id != null && (deleted.contains(id) || goes(copies[id]));
    final ids = {...deleted, ...copies.keys.where(goes)};
    final eventIds = await (select(
      txnEvents,
    )..where((e) => e.txnId.isIn(ids))).map((e) => e.eventId).get();
    await (delete(sourceEvents)..where((e) => e.id.isIn(eventIds))).go();
    await (delete(txnEvents)..where((e) => e.txnId.isIn(ids))).go();
    await (delete(txnClassification)..where((c) => c.txnId.isIn(ids))).go();
    await (delete(userDecisions)..where((d) => d.txnId.isIn(ids))).go();
    await (delete(paymentPrompts)..where((p) => p.txnId.isIn(ids))).go();
    final groupIds = await (select(
      txnGroupMembers,
    )..where((m) => m.txnId.isIn(ids))).map((m) => m.groupId).get();
    await (delete(txnGroups)..where((g) => g.id.isIn(groupIds))).go();
    await (delete(
      txnGroupMembers,
    )..where((m) => m.groupId.isIn(groupIds))).go();
    await (update(scanIntents)..where((s) => s.matchedTxnId.isIn(ids))).write(
      const ScanIntentsCompanion(matchedTxnId: Value(null)),
    );
    await (delete(transactions)..where((t) => t.id.isIn(ids))).go();
  }

  /// Every transaction with its classification row (null before the first
  /// classification run), in one query. Copies are left out.
  Future<List<(TxnRow, ClassRow?)>> classifiedTransactions({
    Expression<bool> Function($TransactionsTable t)? where,
  }) {
    final query = select(transactions).join([
      leftOuterJoin(
        txnClassification,
        txnClassification.txnId.equalsExp(transactions.id),
      ),
    ])..where(notACopy);
    if (where != null) query.where(where(transactions));
    return query
        .map(
          (row) => (
            row.readTable(transactions),
            row.readTableOrNull(txnClassification),
          ),
        )
        .get();
  }

  /// Writes [inboxId] onto the SMS event [eventId] when it holds none or a
  /// different one. A re-matched message carries the inbox row it is in now.
  Future<void> healInboxId(int eventId, int inboxId) =>
      (update(
            sourceEvents,
          )..where((e) => e.id.equals(eventId) & e.inboxId.isNotValue(inboxId)))
          .write(SourceEventsCompanion(inboxId: Value(inboxId)));

  /// The earliest SMS event linked to [txnId], with or without an inbox id, or
  /// null (a manual entry, or a payment seen only by email or notification).
  Future<SourceEvent?> smsEventOf(int txnId) {
    final query =
        select(sourceEvents).join([
            innerJoin(txnEvents, txnEvents.eventId.equalsExp(sourceEvents.id)),
          ])
          ..where(
            txnEvents.txnId.equals(txnId) &
                sourceEvents.channel.equals(Channel.sms.name),
          )
          ..orderBy([OrderingTerm.asc(sourceEvents.receivedAt)])
          ..limit(1);
    return query.map((row) => row.readTable(sourceEvents)).getSingleOrNull();
  }

  /// The template id of every parsed event linked to [txnId].
  Future<List<String?>> templateIdsOf(int txnId) {
    final query = select(sourceEvents).join([
      innerJoin(txnEvents, txnEvents.eventId.equalsExp(sourceEvents.id)),
    ])..where(txnEvents.txnId.equals(txnId));
    return query.map((row) => row.read(sourceEvents.templateId)).get();
  }

  /// Every `sender` value stored on an event, once each.
  Future<List<String>> distinctSenders() async {
    final query = selectOnly(sourceEvents, distinct: true)
      ..addColumns([sourceEvents.sender]);
    return query.map((row) => row.read(sourceEvents.sender)!).get();
  }

  /// Sets only the columns [changes] names on the prompt row of [txnId],
  /// creating it when absent.
  Future<void> savePrompt(int txnId, PaymentPromptsCompanion changes) =>
      into(paymentPrompts).insert(
        changes.copyWith(txnId: Value(txnId)),
        onConflict: DoUpdate((_) => changes),
      );

  Future<void> countNonFinancial(String kind) => _bump(kind);

  /// Remembers a Gmail message id read as no payment by bundle
  /// [bundleVersion]; a newer read replaces the version.
  Future<void> markEmailSeen(String messageId, int bundleVersion) =>
      into(seenEmails).insert(
        SeenEmailsCompanion.insert(
          messageId: messageId,
          bundleVersion: bundleVersion,
        ),
        mode: InsertMode.insertOrReplace,
      );

  /// Forgets every remembered id (a new sender or a relink re-reads mail).
  Future<void> clearSeenEmails() => delete(seenEmails).go();

  /// Counts a message that moves money but comes from a sender the app has no
  /// bank for. [code] is the sender code only, never any text of the message.
  Future<void> countUnreadSender(String code) => _bump('$unreadPrefix$code');

  /// How many distinct unread sender codes were counted.
  Future<int> unreadSenderCount() async {
    final count = countAll();
    final query = selectOnly(ingestStats)
      ..addColumns([count])
      ..where(ingestStats.kind.like('$unreadPrefix%'));
    return (await query.map((row) => row.read(count)!).getSingle());
  }

  Future<void> _bump(String kind) => into(ingestStats).insert(
    IngestStatsCompanion.insert(kind: kind, count: 1),
    onConflict: DoUpdate(
      (old) =>
          IngestStatsCompanion.custom(count: old.count + const Constant(1)),
    ),
  );
}

int? _twinOf(String? reason) =>
    reason != null && reason.startsWith(twinReasonPrefix)
    ? int.tryParse(reason.substring(twinReasonPrefix.length))
    : null;
