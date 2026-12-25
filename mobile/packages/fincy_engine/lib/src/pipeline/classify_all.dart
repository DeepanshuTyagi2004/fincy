import 'dart:convert';
import 'dart:math' show min;

import 'package:drift/drift.dart';

import '../classify/classifier.dart';
import '../classify/learned_words.dart';
import '../classify/linked_groups.dart';
import '../classify/merchants.dart';
import '../classify/shop_words.dart';
import '../classify/transfers.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import '../ingest/channel.dart';
import '../parse/bundle.dart';
import '../parse/generic.dart';
import '../patterns/patterns.dart';
import '../rules/rules.dart';
import '../scan/mcc.dart';
import '../scan/scan_match.dart';
import '../store/database.dart';
import 'cash_parts.dart';
import 'same_payment.dart';

/// A dismissed pattern may come back after this long.
const dismissalPeriod = Duration(days: 60);

/// Decision kinds stored in `user_decisions.kind`.
const decisionCategory = 'category';
const decisionTransfer = 'transfer';
const decisionLooksRight = 'looksRight';
const decisionExclude = 'exclude';
const decisionNote = 'note';

/// The user's share of a split payment: value `<paise>:<splitId>`, or
/// `<paise>/<splitPaise>:<splitId>` when the split's own amount is known.
const decisionSplitShare = 'splitShare';

/// The `(share, splitId, splitAmount)` in a [decisionSplitShare] value; null
/// when it does not parse. `splitAmount` is the amount that was split, null
/// for a value saved before it was recorded.
({int share, String splitId, int? splitAmount})? parseSplitShare(
  String? value,
) {
  if (value == null) return null;
  final at = value.indexOf(':');
  if (at <= 0) return null;
  final head = value.substring(0, at).split('/');
  if (head.length > 2) return null;
  final share = int.tryParse(head.first);
  if (share == null || share < 0) return null;
  final splitAmount = head.length == 2 ? int.tryParse(head.last) : null;
  if (head.length == 2 && (splitAmount == null || splitAmount < share)) {
    return null;
  }
  return (
    share: share,
    splitId: value.substring(at + 1),
    splitAmount: splitAmount,
  );
}

/// What a split payment of [paid] counts as the user's own spend. When only
/// part of the payment was split ([splitAmount] below [paid]), the part that
/// was not split is still the user's, so only what the others owe leaves
/// spend. Otherwise it is the user's [share], never more than was paid.
int splitCountedPaise({
  required int paid,
  required int share,
  int? splitAmount,
}) {
  if (splitAmount == null || splitAmount >= paid) return min(share, paid);
  return paid - (splitAmount - share);
}

/// The parts of a payment the user settled up with: value
/// `<paise>:<settlementId>`, several joined by commas.
const decisionSettlementLink = 'settlementLink';

/// The parts in a [decisionSettlementLink] value; a part that does not parse
/// is left out.
List<({int settled, String settlementId})> parseSettlementLinks(String? value) {
  final links = <({int settled, String settlementId})>[];
  for (final part in value?.split(',') ?? const <String>[]) {
    final at = part.indexOf(':');
    if (at <= 0) continue;
    final settled = int.tryParse(part.substring(0, at));
    if (settled == null || settled <= 0) continue;
    links.add((settled: settled, settlementId: part.substring(at + 1)));
  }
  return links;
}

/// The stored form of [links].
String settlementLinksValue(
  Iterable<({int settled, String settlementId})> links,
) => [for (final l in links) '${l.settled}:${l.settlementId}'].join(',');

/// What all the parts in [links] add up to.
int settledTotal(Iterable<({int settled, String settlementId})> links) =>
    links.fold(0, (sum, l) => sum + l.settled);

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
  required ShopWords words,
  required Map<String, BankTemplate> templates,
  String? userName,
  required DateTime nowUtc,
}) => db.transaction(() async {
  await syncCashParts(db);
  final cash = await cashParts(db);
  final copies = await sameCopies(db);
  // A cash entry is not classified: it takes its payment's verdict below. A
  // copy is no payment of its own.
  final rows = [
    for (final r in await db.select(db.transactions).get())
      if (!cash.containsKey(r.id) && !copies.containsKey(r.id)) r,
  ];
  final decisions = await decisionsByTxn(db);
  final subcategories = await chosenSubcategories(db);
  final templateIds = await templateIdsByTxn(db);
  final appOnly = await notificationOnlyTxns(db);
  final ambiguous = await ambiguousTxns(db);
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

  final inputs = await _withGroups(
    db,
    await _withScans(db, unscanned, nowUtc),
    nowUtc,
  );

  final patternTxns = [for (final i in inputs) ?patternTxnOf(i)];
  final detected = detectPatterns(patternTxns, nowUtc: nowUtc);
  await _savePatterns(db, detected, nowUtc);
  final confirmed = await confirmedPatterns(db);
  final learned = learnBySide(learnSamplesOf(inputs), words);
  final customNames = await customNamesOf(db, words);

  // Oldest first, so each payment is classified knowing how often its payee
  // had been paid by then.
  final oldestFirst = [...inputs]
    ..sort((a, b) {
      final byTime = a.occurredAt.compareTo(b.occurredAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  final payeeCounts = <String, int>{};
  void count(String? key) {
    if (key != null) payeeCounts[key] = (payeeCounts[key] ?? 0) + 1;
  }

  final computed = [
    for (final i in oldestFirst)
      if (count(patternTxnOf(i)?.payeeKey) case _)
        classRowOf(
          i,
          classify(
            i,
            patterns: confirmed,
            payeeCounts: payeeCounts,
            words: words,
            learned: learned.spend,
            learnedIncome: learned.income,
            learnedPayers: learned.payers,
            customNames: customNames,
          ),
          decisions: decisions,
          templateIds: templateIds,
          ambiguous: ambiguous,
        ),
  ];
  await _refreshUndetected(
    db,
    detected: {for (final c in detected) c.id},
    patternTxns: patternTxns,
    computed: computed,
    nowUtc: nowUtc,
  );
  final verdicts = {for (final c in computed) c.txnId: c};
  for (final MapEntry(key: entry, value: paid) in cash.entries) {
    final of = verdicts[paid]!;
    computed.add(
      ClassRow(
        txnId: entry,
        ledgerClass: of.ledgerClass,
        category: of.category,
        subcategory: of.subcategory,
        categorySource: of.categorySource,
        merchantId: of.merchantId,
        unsure: false,
      ),
    );
  }
  // Write only what differs from the stored rows, so a run that changes
  // nothing writes nothing and no watcher fires.
  final stored = {
    for (final r in await db.select(db.txnClassification).get()) r.txnId: r,
  };
  final changed = [
    for (final c in computed)
      if (stored[c.txnId] != c) c,
  ];
  final keep = {for (final c in computed) c.txnId};
  final gone = [
    for (final id in stored.keys)
      if (!keep.contains(id)) id,
  ];
  if (gone.isNotEmpty) {
    await (db.delete(
      db.txnClassification,
    )..where((c) => c.txnId.isIn(gone))).go();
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
  if (gone.isNotEmpty || changed.isNotEmpty) {
    await db.setCursor(
      classifiedAt,
      nowUtc.millisecondsSinceEpoch ~/ Duration.millisecondsPerSecond,
    );
    // These rows have their subcategories: nothing to fill on the first read.
    await db.setCursor(subcategoriesFilled, 1);
  }
});

/// The spend and income payments the user sorted, by hand or by a rule, as
/// learning samples. A payment's own earlier `learned` category is never among
/// them: only the user's choices on [inputs] count. A hand-added entry teaches
/// nothing: its category belongs to it alone, whatever name it was given.
Iterable<LearnSample> learnSamplesOf(Iterable<ClassInput> inputs) => [
  for (final i in inputs)
    if (!i.typedIn &&
        (effectiveClass(i) == LedgerClass.spend ||
            effectiveClass(i) == LedgerClass.income) &&
        (i.counterparty != null || i.upiId != null) &&
        (i.userCategory ?? i.ruleCategory) != null)
      ?sampleOf(
        name: i.counterparty,
        upiId: i.upiId,
        category: (i.userCategory ?? i.ruleCategory)!,
        income: effectiveClass(i) == LedgerClass.income,
      ),
];

/// One learning sample, or null for a payee with no usable key, or a category
/// of the other direction than [income].
LearnSample? sampleOf({
  required String? name,
  required String? upiId,
  required String category,
  required bool income,
}) {
  final key = payeeKeyOf(upiId: upiId, counterparty: name);
  // A person is never a shop: never learn into the transfer label.
  return key == null ||
          category == transferCategory ||
          incomeCategoryKeys.contains(category) != income
      ? null
      : LearnSample(
          payeeKey: key,
          cleanedName: name == null ? '' : cleanPayee(name),
          category: category,
        );
}

/// The name words of the user's own categories, by custom category id.
Future<Map<String, String>> customNamesOf(
  FincyDatabase db,
  ShopWords words,
) async => customNameWords([
  for (final c in await db.select(db.customCategories).get())
    (id: c.id, name: c.name),
], words);

/// One merchant lookup per distinct payee, not per row.
Map<int, Merchant?> merchantsOf(
  Iterable<TxnRow> rows,
  MerchantDirectory merchants,
) {
  final matched = <(String?, String?), Merchant?>{};
  return {
    for (final r in rows)
      r.id: matched.putIfAbsent((
        r.counterparty,
        r.upiId,
      ), () => merchants.match(counterparty: r.counterparty, upiId: r.upiId)),
  };
}

/// The transfer verdicts for [rows].
///
/// A row the user decided is kept out of detection, so an undo on one leg
/// of a pair frees the other leg too. A guess still held in review and a row
/// the user excluded are not payments yet, so they never pair.
Map<int, TransferMark> transferMarksOf(
  Iterable<TxnRow> rows, {
  required Map<int, Map<String, String>> decisions,
  required Map<int, List<String?>> templateIds,
  required Set<int> notificationOnly,
  required Map<String, BankTemplate> templates,
  required Map<int, Merchant?> merchantOf,
  String? userName,
}) => findTransfers([
  for (final r in rows)
    if (pairsAsTransfer(
      r,
      decisions[r.id],
      templateIds[r.id],
      fromPaymentApp: notificationOnly.contains(r.id),
    ))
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
        merchant: merchantOf[r.id],
        byCard: r.method == PaymentMethod.card.name,
      ),
], userName: userName);

/// True when [r] takes part in transfer detection (see [transferMarksOf]).
bool pairsAsTransfer(
  TxnRow r,
  Map<String, String>? decided,
  List<String?>? templateIds, {
  required bool fromPaymentApp,
}) =>
    decided?[decisionTransfer] == null &&
    decided?[decisionExclude] == null &&
    // Shared with others or settled with one: never the user's own accounts.
    decided?[decisionSplitShare] == null &&
    decided?[decisionSettlementLink] == null &&
    _ingestClassOf(r, decided, templateIds, fromPaymentApp) !=
        LedgerClass.needsReview;

/// What the classifier reads of [r], before scan and group marks.
ClassInput classInputOf(
  TxnRow r, {
  required Map<String, String>? decisions,
  required List<String?>? templateIds,
  required bool fromPaymentApp,
  required TransferMark? mark,
  required Merchant? merchant,
  required String? userSubcategory,
  required CategoryRule? rule,
}) => ClassInput(
  id: r.id,
  amount: Paise(r.amountPaise),
  direction: Direction.values.byName(r.direction),
  ingestClass: _ingestClassOf(r, decisions, templateIds, fromPaymentApp),
  occurredAt: r.occurredAt.toUtc(),
  counterparty: r.counterparty,
  upiId: r.upiId,
  creditHint: CreditHint.values.asNameMap()[r.creditHint],
  userCategory: decisions?[decisionCategory],
  userSubcategory: userSubcategory,
  // No source events: the user typed it in.
  typedIn: templateIds == null,
  userTransfer: switch (decisions?[decisionTransfer]) {
    null => null,
    final v => v == 'true',
  },
  excluded: decisions?[decisionExclude] != null,
  mark: mark,
  merchant: merchant,
  ruleCategory: rule?.category,
  ruleSubcategory: rule?.subcategory,
);

/// The stored verdict for [i]: [result] plus the unsure flag and group marks.
ClassRow classRowOf(
  ClassInput i,
  ClassResult result, {
  required Map<int, Map<String, String>> decisions,
  required Map<int, List<String?>> templateIds,
  required Set<int> ambiguous,
}) {
  final ids = templateIds[i.id] ?? const [];
  final unsure =
      (ambiguous.contains(i.id) ||
          ids.isNotEmpty && ids.every(isGenericTemplateId)) &&
      decisions[i.id]?[decisionLooksRight] == null &&
      !i.excluded;
  // A payment the user split counts only their share. It is in no clubbed
  // group (see [linkedPaymentIds]).
  final split = i.direction == Direction.debit
      ? parseSplitShare(decisions[i.id]?[decisionSplitShare])
      : null;
  // A settled credit is a repayment: only the part not settled is income.
  final settled = i.direction == Direction.credit && split == null
      ? settledTotal(
          parseSettlementLinks(decisions[i.id]?[decisionSettlementLink]),
        )
      : 0;
  return ClassRow(
    txnId: i.id,
    ledgerClass: result.ledgerClass.name,
    category: result.category,
    subcategory: result.subcategory,
    categorySource: result.source.name,
    merchantId: result.merchantId,
    patternId: result.patternId,
    transferKind: result.transferKind?.name,
    linkedTxnId: result.linkedTxnId,
    unsure: unsure,
    groupId: i.group?.id,
    groupRole: i.group?.role?.name,
    // Clamped: a later amount correction never counts more than was paid.
    effectiveAmountPaise: split != null
        ? splitCountedPaise(
            paid: i.amount.value,
            share: split.share,
            splitAmount: split.splitAmount,
          )
        : settled > 0
        ? i.amount.value - min(settled, i.amount.value)
        : i.group?.amount?.value,
    effectiveDirection: i.group?.direction?.name,
  );
}

/// The scan [s] as the matcher reads it.
ScanIntent scanIntentOf(ScanRow s) => ScanIntent(
  id: s.id,
  payeeAddress: s.pa,
  payeeName: s.pn,
  amount: s.amountPaise == null ? null : Paise(s.amountPaise!),
  scannedAt: s.scannedAt.toUtc(),
);

/// The category a scan's MCC gives the payment it matched.
String? scanCategoryOf(ScanRow s) =>
    s.mc == null ? null : categoryForMcc(s.mc!);

/// The payments a scan may claim: a debit that counts as spend.
List<ScanCandidate> scanCandidatesOf(Iterable<ClassInput> inputs) => [
  for (final i in inputs)
    if (i.direction == Direction.debit &&
        effectiveClass(i) == LedgerClass.spend)
      ScanCandidate(
        id: i.id,
        amount: i.amount,
        at: i.occurredAt,
        upiId: i.upiId,
        counterparty: i.counterparty,
      ),
];

/// Matches the stored scans to payments, records each match in
/// `scan_intents.matchedTxnId`, and gives every matched payment the category
/// of its scan's MCC. Also deletes unmatched scans past [scanRetention]; a
/// matched one stays, so its payment keeps the scan's category and payee. Only a debit
/// that counts as spend can match: not a transfer, a held guess or an
/// excluded row.
Future<List<ClassInput>> _withScans(
  FincyDatabase db,
  List<ClassInput> inputs,
  DateTime nowUtc,
) async {
  final all = await db.select(db.scanIntents).get();
  if (all.isEmpty) return inputs;
  final cutoff = nowUtc.subtract(scanRetention);
  final expired = {
    for (final s in all)
      if (s.matchedTxnId == null && s.scannedAt.isBefore(cutoff)) s.id,
  };
  if (expired.isNotEmpty) {
    await (db.delete(db.scanIntents)..where((s) => s.id.isIn(expired))).go();
  }
  final rows = [
    for (final s in all)
      if (!expired.contains(s.id)) s,
  ];
  if (rows.isEmpty) return inputs;
  final matches = matchScans([
    for (final s in rows) scanIntentOf(s),
  ], scanCandidatesOf(inputs));
  final categoryOf = <int, String?>{};
  for (final s in rows) {
    final txnId = matches[s.id];
    if (txnId != null) {
      categoryOf[txnId] = scanCategoryOf(s);
    }
    if (s.matchedTxnId != txnId) {
      await (db.update(db.scanIntents)..where((r) => r.id.equals(s.id))).write(
        ScanIntentsCompanion(matchedTxnId: Value(txnId)),
      );
    }
  }
  return [for (final i in inputs) i.withScanCategory(categoryOf[i.id])];
}

/// `txn_groups.status` values.
const groupSuggested = 'suggested';
const groupClubbed = 'clubbed';
const groupSeparate = 'separate';

/// The payments the user split or settled up. Each already counts less than
/// its amount, so it is never in a linked group, which nets full amounts.
Future<Set<int>> linkedPaymentIds(FincyDatabase db) async => {
  // A cash entry is part of a split payment, so it is never linked either.
  ...(await cashParts(db)).keys,
  // Nor is a copy: it is no payment of its own.
  ...(await sameCopies(db)).keys,
  ...await (db.select(db.userDecisions)..where(
        (d) => d.kind.isIn(const [decisionSplitShare, decisionSettlementLink]),
      ))
      .map((d) => d.txnId)
      .get(),
};

/// The split or settled payments still stored in a clubbed group: a club
/// made before they were refused, or one that was waiting when they were.
Future<List<int>> clubbedLinkedIds(FincyDatabase db) async {
  final clubs = db.selectOnly(db.txnGroups)
    ..addColumns([db.txnGroups.id])
    ..where(db.txnGroups.status.equals(groupClubbed));
  final linked = await linkedPaymentIds(db);
  return (db.select(db.txnGroupMembers)
        ..where((m) => m.txnId.isIn(linked) & m.groupId.isInQuery(clubs)))
      .map((m) => m.txnId)
      .get();
}

/// Takes [txnId] out of its linked groups. A group left with fewer than two
/// members, or still `suggested`, is deleted (the classify run suggests it
/// again). A `clubbed` or `separate` group keeps its status and gets its
/// member key (the sorted ids) updated, after any other group already
/// holding that key is removed: `member_key` is unique. With [onlyStatus]
/// the groups of any other status are left as they are.
Future<void> leaveGroups(
  FincyDatabase db,
  int txnId, {
  String? onlyStatus,
}) async {
  final groupIds = await (db.select(
    db.txnGroupMembers,
  )..where((m) => m.txnId.equals(txnId))).map((m) => m.groupId).get();
  for (final groupId in groupIds) {
    final group = await (db.select(
      db.txnGroups,
    )..where((g) => g.id.equals(groupId))).getSingle();
    if (onlyStatus != null && group.status != onlyStatus) continue;
    await (db.delete(
      db.txnGroupMembers,
    )..where((m) => m.groupId.equals(groupId) & m.txnId.equals(txnId))).go();
    final rest = await (db.select(
      db.txnGroupMembers,
    )..where((m) => m.groupId.equals(groupId))).map((m) => m.txnId).get();
    if (rest.length < linkMinMembers || group.status == groupSuggested) {
      await _deleteGroups(db, [groupId]);
      continue;
    }
    final key = (rest..sort()).join(',');
    final clash =
        await (db.select(db.txnGroups)..where(
              (g) => g.memberKey.equals(key) & g.id.equals(groupId).not(),
            ))
            .get();
    await _deleteGroups(db, [for (final g in clash) g.id]);
    await (db.update(db.txnGroups)..where((g) => g.id.equals(groupId))).write(
      TxnGroupsCompanion(memberKey: Value(key)),
    );
  }
}

Future<void> _deleteGroups(FincyDatabase db, List<int> ids) async {
  await (db.delete(db.txnGroupMembers)..where((m) => m.groupId.isIn(ids))).go();
  await (db.delete(db.txnGroups)..where((g) => g.id.isIn(ids))).go();
}

/// Finds the linked-payment groups among the payments that count, keeps
/// `txn_groups` in step, and marks each payment with its group. A group is
/// new when its member set is; the user's answer is kept per member set, so
/// it survives every run. A suggested group that is no longer found is
/// deleted; an answered one is kept for when its payments are found again.
Future<List<ClassInput>> _withGroups(
  FincyDatabase db,
  List<ClassInput> inputs,
  DateTime nowUtc,
) async {
  for (final txnId in await clubbedLinkedIds(db)) {
    await leaveGroups(db, txnId, onlyStatus: groupClubbed);
  }
  final linked = await linkedPaymentIds(db);
  final links = <LinkTxn>[];
  for (final i in inputs) {
    if (i.direction == Direction.unknown || linked.contains(i.id)) continue;
    final cls = effectiveClass(i);
    if (cls != LedgerClass.spend && cls != LedgerClass.income) continue;
    final key = payeeKeyOf(upiId: i.upiId, counterparty: i.counterparty);
    if (key == null) continue;
    links.add(
      LinkTxn(
        id: i.id,
        amount: i.amount,
        direction: i.direction,
        at: i.occurredAt,
        key: key,
      ),
    );
  }
  final stored = {
    for (final g in await db.select(db.txnGroups).get()) g.memberKey: g,
  };
  final clubbed = await _activeClubs(db, stored.values, inputs);
  final taken = {for (final c in clubbed) ...c.memberIds};
  // A clubbed group is the user's chosen set (#112): its payments, and only
  // those, are out of detection, so a payment left out is not offered again
  // with the same group.
  final found = findLinkedGroups([
    for (final l in links)
      if (!taken.contains(l.id)) l,
  ]);
  final foundKeys = {for (final f in found) f.memberKey};
  final stale = [
    for (final g in stored.values)
      if (g.status == groupSuggested && !foundKeys.contains(g.memberKey)) g.id,
  ];
  if (stale.isNotEmpty) {
    await (db.delete(db.txnGroups)..where((g) => g.id.isIn(stale))).go();
    await (db.delete(
      db.txnGroupMembers,
    )..where((m) => m.groupId.isIn(stale))).go();
  }
  final known = {for (final g in stored.values) g.memberKey: (g.id, g.status)};
  final fresh = [
    for (final g in found)
      if (!stored.containsKey(g.memberKey)) g,
  ];
  if (fresh.isNotEmpty) {
    await db.batch(
      (b) => b.insertAll(db.txnGroups, [
        for (final g in fresh)
          TxnGroupsCompanion.insert(
            memberKey: g.memberKey,
            status: groupSuggested,
            createdAt: nowUtc,
          ),
      ]),
    );
    final idOf = {
      for (final g in await db.select(db.txnGroups).get()) g.memberKey: g.id,
    };
    await db.batch(
      (b) => b.insertAll(db.txnGroupMembers, [
        for (final g in fresh)
          for (final txnId in g.memberIds)
            TxnGroupMembersCompanion.insert(
              groupId: idOf[g.memberKey]!,
              txnId: txnId,
            ),
      ]),
    );
    for (final g in fresh) {
      known[g.memberKey] = (idOf[g.memberKey]!, groupSuggested);
    }
  }
  final marks = <int, GroupMark>{};
  for (final g in found) {
    final (id, status) = known[g.memberKey]!;
    if (status == groupSeparate) continue;
    for (final txnId in g.memberIds) {
      marks[txnId] = GroupMark(id);
    }
  }
  for (final c in clubbed) {
    for (final txnId in c.memberIds) {
      marks[txnId] = txnId == c.anchorId
          ? GroupMark(
              c.id,
              role: GroupRole.anchor,
              amount: c.net,
              direction: c.netDirection,
            )
          : GroupMark(c.id, role: GroupRole.member);
    }
  }
  return [for (final i in inputs) i.withGroup(marks[i.id])];
}

/// A clubbed group that counts now: every one of its payments still counts as
/// spend or income. One with a payment out (excluded, now a transfer, or
/// deleted) waits, unmarked, for it to return.
final class _ActiveClub {
  const _ActiveClub(
    this.id,
    this.memberIds,
    this.anchorId,
    this.net,
    this.netDirection,
  );

  final int id;
  final List<int> memberIds;
  final int anchorId;
  final Paise net;
  final Direction netDirection;
}

Future<List<_ActiveClub>> _activeClubs(
  FincyDatabase db,
  Iterable<GroupRow> groups,
  List<ClassInput> inputs,
) async {
  final byId = {for (final i in inputs) i.id: i};
  final counted = {
    for (final i in inputs)
      if (i.direction != Direction.unknown &&
          switch (effectiveClass(i)) {
            LedgerClass.spend || LedgerClass.income => true,
            _ => false,
          })
        i.id,
  };
  final membersOf = <int, List<int>>{};
  for (final m in await db.select(db.txnGroupMembers).get()) {
    membersOf.putIfAbsent(m.groupId, () => []).add(m.txnId);
  }
  final clubs = <_ActiveClub>[];
  for (final g in groups) {
    final ids = membersOf[g.id] ?? const <int>[];
    if (g.status != groupClubbed ||
        ids.length < linkMinMembers ||
        !ids.every(counted.contains)) {
      continue;
    }
    final members = [for (final id in ids) byId[id]!]
      ..sort((a, b) {
        final byTime = a.occurredAt.compareTo(b.occurredAt);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
    var net = 0;
    for (final m in members) {
      net += m.direction == Direction.credit ? m.amount.value : -m.amount.value;
    }
    clubs.add(
      _ActiveClub(
        g.id,
        ids,
        members.first.id,
        Paise(net.abs()),
        net > 0
            ? Direction.credit
            : net < 0
            ? Direction.debit
            : Direction.unknown,
      ),
    );
  }
  return clubs;
}

/// The class ingest stored. A guessed read from a sender the bank list does
/// not know is stored as `needsReview`; once the user says it looks right it
/// counts as its read direction.
///
/// A row only generic readings made that is not clear enough to count alone
/// (#166) is `needsReview` too, whatever an older bundle stored, unless the
/// user has already decided anything about it.
LedgerClass _ingestClassOf(
  TxnRow r,
  Map<String, String>? decided,
  List<String?>? templateIds,
  bool fromPaymentApp,
) {
  final stored = LedgerClass.values.byName(r.ledgerClass);
  final direction = Direction.values.byName(r.direction);
  if (stored == LedgerClass.needsReview) {
    return decided?[decisionLooksRight] != null
        ? ledgerClassOf(direction)
        : stored;
  }
  final guessOnly =
      templateIds != null &&
      templateIds.isNotEmpty &&
      templateIds.every(isGenericTemplateId);
  if (!guessOnly || (decided != null && decided.isNotEmpty)) return stored;
  return genericCountsAlone(
        direction: direction,
        accountLast4: r.accountLast4,
        counterparty: r.counterparty,
        upiId: r.upiId,
        reference: r.reference,
        creditHint: r.creditHint,
        fromPaymentApp: fromPaymentApp,
        cashWithdrawal: templateIds.any(isCashTemplateId),
      )
      ? stored
      : LedgerClass.needsReview;
}

bool _isCardPayment(List<String?>? ids, Map<String, BankTemplate> templates) =>
    ids != null &&
    ids.any(
      (id) =>
          id == genericCardPaymentTemplateId ||
          templates[id]?.kind == TemplateKind.cardPayment,
    );

/// The user's decisions per transaction, of [only] when given.
Future<Map<int, Map<String, String>>> decisionsByTxn(
  FincyDatabase db, [
  Iterable<int>? only,
]) async {
  final query = db.select(db.userDecisions);
  if (only != null) query.where((d) => d.txnId.isIn(only));
  final byTxn = <int, Map<String, String>>{};
  for (final d in await query.get()) {
    byTxn.putIfAbsent(d.txnId, () => {})[d.kind] = d.value;
  }
  return byTxn;
}

/// The subcategory of each payment's category decision that has one, of
/// [only] when given.
Future<Map<int, String>> chosenSubcategories(
  FincyDatabase db, [
  Iterable<int>? only,
]) async {
  final query = db.select(db.userDecisions)
    ..where((d) => d.kind.equals(decisionCategory) & d.subcategory.isNotNull());
  if (only != null) query.where((d) => d.txnId.isIn(only));
  return {for (final d in await query.get()) d.txnId: d.subcategory!};
}

/// Transactions whose events all came from app notifications. Their generic
/// readings count without an account ending (the app stands in for it). Of
/// [only] when given.
Future<Set<int>> notificationOnlyTxns(
  FincyDatabase db, [
  Iterable<int>? only,
]) async => {
  for (final e in (await db.channelsByTxn(only)).entries)
    if (e.value.every((c) => c == Channel.notification)) e.key,
};

/// The template ids of each transaction's events, of [only] when given.
Future<Map<int, List<String?>>> templateIdsByTxn(
  FincyDatabase db, [
  Iterable<int>? only,
]) async {
  final query = db.select(db.txnEvents).join([
    innerJoin(
      db.sourceEvents,
      db.sourceEvents.id.equalsExp(db.txnEvents.eventId),
    ),
  ]);
  if (only != null) query.where(db.txnEvents.txnId.isIn(only));
  final byTxn = <int, List<String?>>{};
  for (final row in await query.get()) {
    byTxn
        .putIfAbsent(row.read(db.txnEvents.txnId)!, () => [])
        .add(row.read(db.sourceEvents.templateId));
  }
  return byTxn;
}

/// Transactions an email or notification could not be told apart from
/// another payment for, so Fincy kept it separate and is unsure of it. Of
/// [only] when given.
Future<Set<int>> ambiguousTxns(FincyDatabase db, [Iterable<int>? only]) async {
  final query = db.select(db.txnEvents).join([
    innerJoin(
      db.sourceEvents,
      db.sourceEvents.id.equalsExp(db.txnEvents.eventId),
    ),
  ])..where(db.sourceEvents.reason.equals(ambiguousReason));
  if (only != null) query.where(db.txnEvents.txnId.isIn(only));
  return {for (final row in await query.get()) row.read(db.txnEvents.txnId)!};
}

Future<List<ConfirmedPattern>> confirmedPatterns(FincyDatabase db) async {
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
/// off row keeps its category (and, while its id holds, its rule); when the id
/// drifts to another band step the row moves to the new id with its status,
/// category and dismissal (see [_driftedRow]; a confirmed row's new rule also
/// covers its old one); a dismissed row stays dismissed until
/// [dismissalPeriod] passes or its evidence doubles; a suggested or insight
/// row that is no longer detected is deleted. A confirmed or turned off row
/// that is no longer detected is left to [_refreshUndetected].
Future<void> _savePatterns(
  FincyDatabase db,
  List<PatternCandidate> detected,
  DateTime nowUtc,
) async {
  final stored = {
    for (final p in await db.select(db.patternCandidates).get()) p.id: p,
  };
  final seen = <String>{};
  final detectedIds = {for (final c in detected) c.id};
  for (final c in detected) {
    seen.add(c.id);
    final carried = stored.containsKey(c.id)
        ? null
        : _driftedRow(stored.values, detectedIds, c);
    final old = stored[c.id] ?? carried;
    // ponytail: the ids ride in facts_json (no schema change); a candidate
    // with thousands of payments (day parts) stores them all.
    final facts = jsonEncode({...c.facts, patternTxnIdsKey: c.txnIds});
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
      if (old != null &&
          old.kind == fresh.kind.value &&
          old.ruleJson == fresh.ruleJson.value &&
          old.category == c.category &&
          old.status == fresh.status.value &&
          old.evidence == c.evidence &&
          old.factsJson == facts) {
        continue;
      }
      await db.into(db.patternCandidates).insertOnConflictUpdate(fresh);
      continue;
    }
    final status = _statusOf(old, c, nowUtc);
    final back = status == PatternStatus.suggested.name;
    if (carried != null) {
      // The user's answer moves with the pattern to its new id.
      stored.remove(carried.id);
      await (db.delete(
        db.patternCandidates,
      )..where((p) => p.id.equals(carried.id))).go();
      await db
          .into(db.patternCandidates)
          .insert(
            fresh.copyWith(
              status: Value(status),
              // Payments the user's confirmed rule sorted stay sorted.
              ruleJson: status == PatternStatus.confirmed.name
                  ? Value(_widenedRuleJson(c.rule!, carried))
                  : const Value.absent(),
              category: Value(back ? c.category : carried.category),
              dismissedAt: Value(back ? null : carried.dismissedAt),
              dismissedEvidence: Value(back ? null : carried.dismissedEvidence),
            ),
          );
      continue;
    }
    if (!back &&
        status == old.status &&
        old.evidence == c.evidence &&
        old.factsJson == facts) {
      continue;
    }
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
  if (stale.isNotEmpty) {
    await (db.delete(
      db.patternCandidates,
    )..where((p) => p.id.isIn(stale))).go();
  }
}

/// Counts again the payments of every confirmed or turned off pattern that is
/// not [detected] any more (payments were deleted, linked or marked as
/// transfers), so its card says as many as its list shows. They are the
/// payments it had that are still P2P spend, plus the recent ones it sorted.
/// The user's answer and rule stay, even with no payments left.
Future<void> _refreshUndetected(
  FincyDatabase db, {
  required Set<String> detected,
  required List<PatternTxn> patternTxns,
  required List<ClassRow> computed,
  required DateTime nowUtc,
}) async {
  final answered =
      await (db.select(db.patternCandidates)..where(
            (p) =>
                p.status.isIn([
                  PatternStatus.confirmed.name,
                  PatternStatus.off.name,
                ]) &
                p.id.isNotIn(detected),
          ))
          .get();
  if (answered.isEmpty) return;
  final p2p = [
    for (final t in patternTxns)
      if (t.p2p) t,
  ];
  final recent = {for (final t in recentTxns(p2p, nowUtc)) t.id};
  final patternOf = {for (final c in computed) c.txnId: c.patternId};
  for (final row in answered) {
    final stored = jsonDecode(row.factsJson) as Map<String, Object?>;
    final had = {...?(stored[patternTxnIdsKey] as List<Object?>?)?.cast<int>()};
    final left = [
      for (final t in p2p)
        if (had.contains(t.id) ||
            (recent.contains(t.id) && patternOf[t.id] == row.id))
          t,
    ];
    final facts = jsonEncode({
      ...stored,
      ...paymentFacts(left),
      patternTxnIdsKey: [for (final t in left) t.id],
    });
    if (facts == row.factsJson && row.evidence == left.length) continue;
    await (db.update(
      db.patternCandidates,
    )..where((p) => p.id.equals(row.id))).write(
      PatternCandidatesCompanion(
        evidence: Value(left.length),
        factsJson: Value(facts),
        updatedAt: Value(nowUtc),
      ),
    );
  }
}

/// What identifies a pattern across band steps: a rides pattern by its start
/// hour, a regular-payee or recurring one by its payee. Null for the rest.
String? _stableKey(PatternKind kind, PatternRule? rule) {
  if (rule == null) return null;
  return switch (kind) {
    PatternKind.rides => '${kind.name}:${rule.startHour}',
    PatternKind.regularPayee || PatternKind.recurring =>
      rule.payeeKey == null ? null : '${kind.name}:${rule.payeeKey}',
    _ => null,
  };
}

/// A confirmed, dismissed or turned-off row of the same stable key as [c],
/// whose own id is not detected any more.
PatternRow? _driftedRow(
  Iterable<PatternRow> stored,
  Set<String> detectedIds,
  PatternCandidate c,
) {
  final key = _stableKey(c.kind, c.rule);
  if (key == null) return null;
  const answered = {'confirmed', 'dismissed', 'off'};
  for (final p in stored) {
    if (!answered.contains(p.status) || detectedIds.contains(p.id)) continue;
    if (p.kind != c.kind.name || p.ruleJson == null) continue;
    final rule = PatternRule.fromJson(
      jsonDecode(p.ruleJson!) as Map<String, Object?>,
    );
    if (_stableKey(c.kind, rule) == key) return p;
  }
  return null;
}

/// [fresh] widened to still cover the rule [old] holds.
String _widenedRuleJson(PatternRule fresh, PatternRow old) {
  final held = PatternRule.fromJson(
    jsonDecode(old.ruleJson!) as Map<String, Object?>,
  );
  return jsonEncode(fresh.including(held).toJson());
}

String _statusOf(PatternRow old, PatternCandidate c, DateTime nowUtc) {
  if (old.status != PatternStatus.dismissed.name) return old.status;
  final at = old.dismissedAt;
  final evidence = old.dismissedEvidence;
  final expired = at != null && nowUtc.difference(at) >= dismissalPeriod;
  final doubled = evidence != null && c.evidence >= 2 * evidence;
  return expired || doubled ? PatternStatus.suggested.name : old.status;
}

/// Sets the user's answer on one pattern candidate: the only writer of
/// `pattern_candidates.status` besides [classifyAll]'s merge, which keeps a
/// confirmed, dismissed or turned-off row as it is. Confirming needs a
/// category, the given one or the candidate's own, and a rule to apply.
/// Confirm and dismiss are allowed from suggested only, turning off from
/// confirmed only; anything else throws [StateError].
/// Dismissing stamps the time and the evidence the 60-day and doubling rules
/// compare with. Throws [ArgumentError] for an unknown id or a missing
/// category.
Future<void> setPatternStatus(
  FincyDatabase db,
  String id,
  PatternStatus status, {
  String? category,
  required DateTime nowUtc,
}) => db.transaction(() async {
  final row = await (db.select(
    db.patternCandidates,
  )..where((p) => p.id.equals(id))).getSingleOrNull();
  if (row == null) throw ArgumentError.value(id, 'id', 'no such pattern');
  final from = status == PatternStatus.off
      ? PatternStatus.confirmed
      : PatternStatus.suggested;
  if (row.status != from.name) {
    throw StateError('cannot set ${status.name} on a ${row.status} pattern');
  }
  final chosen = (category ?? row.category)?.trim().toLowerCase();
  if (status == PatternStatus.confirmed &&
      (row.ruleJson == null || chosen == null || chosen.isEmpty)) {
    throw ArgumentError.value(
      category,
      'category',
      'a confirmed pattern needs a rule and a category',
    );
  }
  final dismissed = status == PatternStatus.dismissed;
  await (db.update(db.patternCandidates)..where((p) => p.id.equals(id))).write(
    PatternCandidatesCompanion(
      status: Value(status.name),
      category: status == PatternStatus.confirmed
          ? Value(chosen)
          : const Value.absent(),
      dismissedAt: Value(dismissed ? nowUtc : null),
      dismissedEvidence: Value(dismissed ? row.evidence : null),
      updatedAt: Value(nowUtc),
    ),
  );
});
