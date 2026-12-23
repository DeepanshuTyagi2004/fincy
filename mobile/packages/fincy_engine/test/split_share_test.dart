import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/pipeline/classify_all.dart'
    show parseSplitShare;
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion, TxnClassificationCompanion, TxnGroupsCompanion;
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late FincyEngine engine;
  final noon = DateTime.utc(2026, 12, 5, 12);

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
  });
  tearDown(() => engine.close());

  Future<int> addDebit() => engine.database
      .into(engine.database.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: 500000,
          direction: 'debit',
          ledgerClass: 'spend',
          occurredAt: noon,
          bank: 'HDFC',
          method: 'upi',
        ),
      );

  Future<LedgerEntry> entry(int id) async =>
      (await engine.watchLedger().first).singleWhere((e) => e.id == id);

  test('split share reduces month spend', () async {
    final id = await addDebit();
    await engine.reclassify();
    expect((await engine.monthSummary(2026, 12)).spend.value, 500000);
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(100000));
    expect((await engine.monthSummary(2026, 12)).spend.value, 100000);
  });

  test('budgetUsage uses share', () async {
    final id = await addDebit();
    await engine.setBudget(monthlyPaise: 900000);
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(100000));
    expect((await engine.budgetUsage(2026, 12)).single.spent.value, 100000);
  });

  test('summarizePeriod uses share', () async {
    final id = await addDebit();
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(100000));
    final s = await engine.periodSummary(
      DateTime.utc(2026, 12),
      DateTime.utc(2027, 1),
    );
    expect(s.spend.value, 100000);
  });

  test('LedgerEntry shows myShare, splitId, paidAmount and amount', () async {
    final id = await addDebit();
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(100000));
    final e = await entry(id);
    expect(e.myShare?.value, 100000);
    expect(e.splitId, 's1');
    expect(e.paidAmount.value, 500000);
    expect(e.amount.value, 100000);
  });

  test('a split of part of the payment keeps the rest in spend', () async {
    final id = await addDebit();
    // Paid 5,000; split 3,000 of it; the user's share of the split is 1,500.
    await engine.setSplitShare(
      id,
      splitId: 's1',
      myShare: Paise(150000),
      splitAmount: Paise(300000),
    );
    expect((await engine.monthSummary(2026, 12)).spend.value, 350000);
    final e = await entry(id);
    expect(e.amount.value, 350000);
    expect(e.myShare?.value, 150000);
    expect(e.paidAmount.value, 500000);
    expect(await engine.txnForSplit('s1'), id);
    await engine.reclassify();
    expect((await engine.monthSummary(2026, 12)).spend.value, 350000);
  });

  test('a split of the whole payment, or more, counts the share', () async {
    final id = await addDebit();
    await engine.setSplitShare(
      id,
      splitId: 's1',
      myShare: Paise(100000),
      splitAmount: Paise(500000),
    );
    expect((await engine.monthSummary(2026, 12)).spend.value, 100000);
    await engine.setSplitShare(
      id,
      splitId: 's1',
      myShare: Paise(100000),
      splitAmount: Paise(600000),
    );
    expect((await engine.monthSummary(2026, 12)).spend.value, 100000);
  });

  test('a share above the payment adds the rest as cash', () async {
    // Paid 5,000 here and more in cash, one split of 8,000, own share 6,000.
    final id = await addDebit();
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(100000));
    await engine.setSplitShare(
      id,
      splitId: 's1',
      myShare: Paise(600000),
      splitAmount: Paise(800000),
    );
    await engine.reclassify();
    // The payment counts in full, and the other 1,000 as its cash part.
    expect((await engine.monthSummary(2026, 12)).spend.value, 600000);
    final e = await entry(id);
    expect(e.amount.value, 500000);
    expect(e.myShare?.value, 600000);
    expect(e.paidAmount.value, 500000);
    expect(await engine.txnForSplit('s1'), id);
  });

  test('a split amount below the share throws', () async {
    final id = await addDebit();
    expect(
      () => engine.setSplitShare(
        id,
        splitId: 's1',
        myShare: Paise(200000),
        splitAmount: Paise(100000),
      ),
      throwsArgumentError,
    );
  });

  test('parseSplitShare reads both forms and refuses bad ones', () {
    expect(parseSplitShare('150:s1'), (
      share: 150,
      splitId: 's1',
      splitAmount: null,
    ));
    expect(parseSplitShare('150/300:s1'), (
      share: 150,
      splitId: 's1',
      splitAmount: 300,
    ));
    expect(parseSplitShare('150/x:s1'), isNull);
    expect(parseSplitShare('150/100:s1'), isNull);
    expect(parseSplitShare('150/300/9:s1'), isNull);
    expect(parseSplitShare('-1:s1'), isNull);
    expect(parseSplitShare(':s1'), isNull);
    expect(parseSplitShare(null), isNull);
  });

  test('clearSplitShare restores 500000', () async {
    final id = await addDebit();
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(100000));
    await engine.clearSplitShare(id);
    expect((await engine.monthSummary(2026, 12)).spend.value, 500000);
    final e = await entry(id);
    expect(e.myShare, isNull);
    expect(e.splitId, isNull);
  });

  test('a zero share keeps the payment listed at 0', () async {
    final id = await addDebit();
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(0));
    expect((await engine.monthSummary(2026, 12)).spend.value, 0);
    expect((await entry(id)).paidAmount.value, 500000);
  });

  test('txnForSplit finds the txn', () async {
    final id = await addDebit();
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(100000));
    expect(await engine.txnForSplit('s1'), id);
    expect(await engine.txnForSplit('nope'), isNull);
    expect(await engine.linkedSplitIds(limit: 5), ['s1']);
    expect(await engine.linkedSplitIds(limit: 0), isEmpty);
  });

  test('share survives full re-read', () async {
    final id = await addDebit();
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(100000));
    await engine.reclassify();
    expect((await engine.monthSummary(2026, 12)).spend.value, 100000);
  });

  test('share > amount throws', () async {
    final id = await addDebit();
    expect(
      () => engine.setSplitShare(id, splitId: 's1', myShare: Paise(500001)),
      throwsArgumentError,
    );
    expect(
      () => engine.setSplitShare(id, splitId: 's1', myShare: Paise(-1)),
      throwsArgumentError,
    );
  });

  test('an unknown payment cannot be split', () async {
    expect(
      () => engine.setSplitShare(999999, splitId: 's1', myShare: Paise(1)),
      throwsArgumentError,
    );
  });

  test('share above a corrected amount is clamped', () async {
    final id = await addDebit();
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(400000));
    await (engine.database.update(engine.database.transactions)
          ..where((t) => t.id.equals(id)))
        .write(const TransactionsCompanion(amountPaise: Value(300000)));
    await engine.reclassify();
    expect((await engine.monthSummary(2026, 12)).spend.value, 300000);
    expect((await entry(id)).myShare?.value, 300000);
  });

  test('a credit cannot be split', () async {
    final id = await engine.database
        .into(engine.database.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: 100000,
            direction: 'credit',
            ledgerClass: 'income',
            occurredAt: noon,
            bank: 'HDFC',
            method: 'upi',
          ),
        );
    expect(
      () => engine.setSplitShare(id, splitId: 's1', myShare: Paise(1000)),
      throwsArgumentError,
    );
  });

  test('set replaces', () async {
    final id = await addDebit();
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(100000));
    await engine.setSplitShare(id, splitId: 's2', myShare: Paise(200000));
    expect((await entry(id)).myShare?.value, 200000);
    expect(await engine.txnForSplit('s1'), isNull);
    expect(await engine.txnForSplit('s2'), id);
    final rows = await (engine.database.select(
      engine.database.userDecisions,
    )..where((d) => d.kind.equals('splitShare'))).get();
    expect(rows, hasLength(1));
  });

  test('wipe removes the share', () async {
    final id = await addDebit();
    await engine.setSplitShare(id, splitId: 's1', myShare: Paise(100000));
    await engine.wipe();
    expect(await engine.txnForSplit('s1'), isNull);
  });

  test('a payment in a clubbed group cannot be split or settled', () async {
    final id = await addDebit();
    await engine.reclassify();
    await engine.database
        .into(engine.database.txnGroups)
        .insert(
          TxnGroupsCompanion.insert(
            memberKey: '$id',
            status: 'clubbed',
            createdAt: noon,
          ),
        );
    final group = await engine.database
        .select(engine.database.txnGroups)
        .getSingle();
    await (engine.database.update(
      engine.database.txnClassification,
    )..where((c) => c.txnId.equals(id))).write(
      TxnClassificationCompanion(
        groupId: Value(group.id),
        groupRole: Value(GroupRole.member.name),
      ),
    );
    expect(
      () => engine.setSplitShare(id, splitId: 's1', myShare: Paise(1)),
      throwsArgumentError,
    );
    expect(
      () => engine.setSettlementLink(id, settlementId: 'x', settled: Paise(1)),
      throwsArgumentError,
    );
  });
}
