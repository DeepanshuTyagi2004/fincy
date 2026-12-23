import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;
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

  test('parts above a corrected amount are capped in stored order', () async {
    final id = await add('credit');
    await engine.setSettlementLinks('x', {id: Paise(30000)});
    await engine.setSettlementLinks('y', {id: Paise(20000)});
    await engine.setSettlementLinks('z', {id: Paise(50000)});
    await (engine.database.update(engine.database.transactions)
          ..where((t) => t.id.equals(id)))
        .write(const TransactionsCompanion(amountPaise: Value(40000)));
    await engine.reclassify();
    final e = await entry(id);
    expect(e.settledPaise?.value, 40000);
    expect(e.settlementLinks, {
      'x': const Paise(30000),
      'y': const Paise(10000),
      'z': const Paise(0),
    });
    for (final MapEntry(key: settlement, value: part) in {
      'x': 30000,
      'y': 10000,
      'z': 0,
    }.entries) {
      final payments = await engine.paymentsForSettlement(settlement);
      expect(payments.single.part.value, part, reason: settlement);
    }
  });

  test('parseSettlementLinks reads old values and lists', () {
    for (final bad in [null, 'nocolon', ':x', 'abc:x', '0:x']) {
      expect(parseSettlementLinks(bad), isEmpty, reason: '$bad');
    }
    expect(parseSettlementLinks('5:x:y').single.settlementId, 'x:y');
    expect(parseSettlementLinks('5:x').single.settled, 5);
    expect(parseSettlementLinks('5:x,7:y').map((l) => l.settlementId), [
      'x',
      'y',
    ]);
    expect(settledTotal(parseSettlementLinks('5:x,7:y')), 12);
  });

  test('wipe removes the link', () async {
    final id = await add('credit');
    await engine.setSettlementLink(id, settlementId: 'x1', settled: Paise(100));
    await engine.wipe();
    expect(await engine.txnForSettlement('x1'), isNull);
  });

  group('several payments and settle-ups', () {
    Future<String?> stored(int id) async =>
        (await (engine.database.select(engine.database.userDecisions)..where(
                  (d) => d.txnId.equals(id) & d.kind.equals('settlementLink'),
                ))
                .getSingleOrNull())
            ?.value;

    test(
      'one payment serves two settle-ups; income drops by the sum',
      () async {
        final a = await add('credit');
        final b = await add('debit');
        await engine.setSettlementLinks('x', {a: Paise(100000), b: Paise(500)});
        await engine.setSettlementLinks('y', {a: Paise(150000)});
        expect(await stored(a), '100000:x,150000:y');
        expect((await engine.monthSummary(2026, 12)).income.value, 250000);
        expect((await engine.monthSummary(2026, 12)).spend.value, 500000);
        final e = await entry(a);
        expect(e.settledPaise?.value, 250000);
        expect(e.settlementId, 'x');
        expect(e.settlementLinks.keys, ['x', 'y']);
        final x = await engine.paymentsForSettlement('x');
        expect(
          {for (final p in x) p.payment.id: p.part.value},
          {a: 100000, b: 500},
        );
        expect((await engine.settlementLeft(a)).value, 250000);
        expect((await engine.settlementLeft(a, except: 'x')).value, 350000);
      },
    );

    test('set and clear touch only that settle-up', () async {
      final a = await add('credit');
      final b = await add('credit');
      await engine.setSettlementLinks('x', {a: Paise(100)});
      await engine.setSettlementLinks('y', {a: Paise(200)});
      await engine.setSettlementLinks('x', {b: Paise(300)});
      expect(await stored(a), '200:y');
      expect(await stored(b), '300:x');
      await engine.setSettlementLinks('y', {a: Paise(500000)});
      await engine.clearSettlementLinks('y');
      expect(await stored(a), isNull);
      expect(await stored(b), '300:x');
      expect(await engine.paymentsForSettlement('y'), isEmpty);
    });

    test('a bad part changes nothing', () async {
      final a = await add('credit');
      final b = await add('debit');
      await engine.setSettlementLinks('x', {a: Paise(100)});
      await engine.setSettlementLinks('y', {a: Paise(400000)});
      await engine.setSplitShare(b, splitId: 's', myShare: Paise(1));
      expect((await engine.settlementLeft(b)).value, 0);
      expect((await engine.settlementLeft(999)).value, 0);
      for (final parts in [
        {a: Paise(100001)},
        {a: Paise(0)},
        {a: Paise(-1)},
        {a: Paise(50), b: Paise(1)},
        {999: Paise(1)},
      ]) {
        await expectLater(
          engine.setSettlementLinks('x', parts),
          throwsArgumentError,
        );
      }
      await expectLater(
        engine.setSettlementLinks('a,b', {a: Paise(1)}),
        throwsArgumentError,
      );
      expect(await stored(a), '100:x,400000:y');
    });

    test('the single-link clear drops every link of the payment', () async {
      final a = await add('credit');
      await engine.setSettlementLinks('x', {a: Paise(100)});
      await engine.setSettlementLinks('y', {a: Paise(200)});
      expect(await engine.txnForSettlement('y'), a);
      await engine.clearSettlementLink(a);
      expect(await stored(a), isNull);
      expect((await engine.monthSummary(2026, 12)).income.value, 500000);
    });
  });

  test('a copy of another payment takes no part of a settle-up', () async {
    final a = await add('debit');
    final b = await add('debit');
    await engine.reclassify();
    final linked = (await engine.linkSamePayment(a, b))!;
    expect(await engine.settlementLeft(linked.copyId), Paise(0));
    expect(await engine.settlementLeft(linked.keptId), Paise(500000));
    await expectLater(
      engine.setSettlementLinks('x1', {linked.copyId: Paise(1000)}),
      throwsArgumentError,
    );
  });

  group('copies of a payment in several settle-ups', () {
    Future<void> expectParts(int id) async {
      expect((await entry(id)).settlementLinks, {
        'x': const Paise(100000),
        'y': const Paise(150000),
      });
      for (final (settlement, part) in [('x', 100000), ('y', 150000)]) {
        final payments = await engine.paymentsForSettlement(settlement);
        expect(
          [for (final p in payments) (p.payment.id, p.part.value)],
          [(id, part)],
        );
      }
      expect((await engine.monthSummary(2026, 12)).spend.value, 500000);
    }

    for (final opened in ['the linked one', 'the other one']) {
      test('link and unlink, opened from $opened', () async {
        final tied = await add('debit');
        final other = await add('debit');
        await engine.setSettlementLinks('x', {tied: Paise(100000)});
        await engine.setSettlementLinks('y', {tied: Paise(150000)});
        final linked = opened == 'the linked one'
            ? (await engine.linkSamePayment(tied, other))!
            : (await engine.linkSamePayment(other, tied))!;
        expect(linked, (keptId: tied, copyId: other));
        await expectParts(tied);
        expect(await engine.settlementLeft(other), const Paise(0));

        await engine.unlinkSamePayment(other);
        expect((await entry(other)).settlementLinks, isEmpty);
        expect((await engine.settlementLeft(other)).value, 500000);
        expect((await entry(tied)).settledPaise?.value, 250000);
        expect((await engine.settlementLeft(tied)).value, 250000);
        expect((await engine.monthSummary(2026, 12)).spend.value, 1000000);
        await engine.clearSettlementLinks('x');
        expect((await entry(tied)).settlementLinks, {'y': const Paise(150000)});
      });
    }

    test('two readings that both settle up are left apart', () async {
      final a = await add('debit');
      final b = await add('debit');
      await engine.setSettlementLinks('x', {a: Paise(100)});
      await engine.setSettlementLinks('y', {b: Paise(100)});
      expect(await engine.linkSamePayment(a, b), isNull);
      expect((await engine.paymentsForSettlement('x')).single.payment.id, a);
      expect((await engine.paymentsForSettlement('y')).single.payment.id, b);
    });
  });
}
