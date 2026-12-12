import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/pipeline/classify_all.dart';
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;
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

  Future<int> add(String direction) => engine.database
      .into(engine.database.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: 500000,
          direction: direction,
          ledgerClass: direction == 'credit' ? 'income' : 'spend',
          occurredAt: noon,
          bank: 'HDFC',
          method: 'upi',
        ),
      );

  Future<LedgerEntry> entry(int id) async =>
      (await engine.watchLedger().first).singleWhere((e) => e.id == id);

  test('a linked credit drops only the settled part from income', () async {
    final id = await add('credit');
    await engine.reclassify();
    expect((await engine.monthSummary(2026, 12)).income.value, 500000);
    await engine.setSettlementLink(
      id,
      settlementId: 'x1',
      settled: Paise(82000),
    );
    expect((await engine.monthSummary(2026, 12)).income.value, 418000);
    final e = await entry(id);
    expect(e.amount.value, 418000);
    expect(e.paidAmount.value, 500000);
    expect(e.settledPaise?.value, 82000);
    expect(e.settlementId, 'x1');
    final p = await engine.periodSummary(
      DateTime.utc(2026, 12),
      DateTime.utc(2027, 1),
    );
    expect(p.income.value, 418000);
  });

  test('settling the whole credit leaves it listed at 0', () async {
    final id = await add('credit');
    await engine.setSettlementLink(
      id,
      settlementId: 'x1',
      settled: Paise(500000),
    );
    expect((await engine.monthSummary(2026, 12)).income.value, 0);
    expect((await entry(id)).amount.value, 0);
  });

  test('a linked debit stays spend', () async {
    final id = await add('debit');
    await engine.setSettlementLink(
      id,
      settlementId: 'x1',
      settled: Paise(82000),
    );
    expect((await engine.monthSummary(2026, 12)).spend.value, 500000);
    final e = await entry(id);
    expect(e.amount.value, 500000);
    expect(e.settledPaise?.value, 82000);
    expect(e.settlementId, 'x1');
  });

  test('clear restores the credit', () async {
    final id = await add('credit');
    await engine.setSettlementLink(
      id,
      settlementId: 'x1',
      settled: Paise(82000),
    );
    await engine.clearSettlementLink(id);
    expect((await engine.monthSummary(2026, 12)).income.value, 500000);
    final e = await entry(id);
    expect(e.settledPaise, isNull);
    expect(e.settlementId, isNull);
    expect(await engine.txnForSettlement('x1'), isNull);
  });

  test('txnForSettlement finds the txn; set replaces', () async {
    final id = await add('credit');
    await engine.setSettlementLink(id, settlementId: 'x1', settled: Paise(100));
    expect(await engine.txnForSettlement('x1'), id);
    expect(await engine.txnForSettlement('nope'), isNull);
    await engine.setSettlementLink(id, settlementId: 'x2', settled: Paise(200));
    expect(await engine.txnForSettlement('x1'), isNull);
    expect(await engine.txnForSettlement('x2'), id);
    final rows = await (engine.database.select(
      engine.database.userDecisions,
    )..where((d) => d.kind.equals('settlementLink'))).get();
    expect(rows, hasLength(1));
  });

  test('out of range and unknown throw', () async {
    final id = await add('credit');
    for (final v in [0, -1, 500001]) {
      expect(
        () =>
            engine.setSettlementLink(id, settlementId: 'x', settled: Paise(v)),
        throwsArgumentError,
      );
    }
    expect(
      () => engine.setSettlementLink(999, settlementId: 'x', settled: Paise(1)),
      throwsArgumentError,
    );
  });

  test('split and settlement link exclude each other', () async {
    final a = await add('debit');
    await engine.setSplitShare(a, splitId: 's1', myShare: Paise(100));
    expect(
      () => engine.setSettlementLink(a, settlementId: 'x', settled: Paise(1)),
      throwsArgumentError,
    );
    final b = await add('debit');
    await engine.setSettlementLink(b, settlementId: 'x', settled: Paise(1));
    expect(
      () => engine.setSplitShare(b, splitId: 's1', myShare: Paise(100)),
      throwsArgumentError,
    );
  });

  test('a link above a corrected amount is clamped', () async {
    final id = await add('credit');
    await engine.setSettlementLink(
      id,
      settlementId: 'x',
      settled: Paise(400000),
    );
    await (engine.database.update(engine.database.transactions)
          ..where((t) => t.id.equals(id)))
        .write(const TransactionsCompanion(amountPaise: Value(300000)));
    await engine.reclassify();
    final e = await entry(id);
    expect(e.amount.value, 0);
    expect(e.settledPaise?.value, 300000);
  });

  test('parseSettlementLink', () {
    expect(parseSettlementLink(null), isNull);
    expect(parseSettlementLink('nocolon'), isNull);
    expect(parseSettlementLink(':x'), isNull);
    expect(parseSettlementLink('abc:x'), isNull);
    expect(parseSettlementLink('0:x'), isNull);
    expect(parseSettlementLink('5:x:y')?.settlementId, 'x:y');
    expect(parseSettlementLink('5:x')?.settled, 5);
  });

  test('wipe removes the link', () async {
    final id = await add('credit');
    await engine.setSettlementLink(id, settlementId: 'x1', settled: Paise(100));
    await engine.wipe();
    expect(await engine.txnForSettlement('x1'), isNull);
  });
}
