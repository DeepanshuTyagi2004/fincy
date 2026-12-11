import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;
import 'package:test/test.dart';

import 'support.dart';

/// A UTC instant for an IST wall-clock time.
DateTime ist(int y, int mo, int d, [int h = 12, int mi = 0]) => DateTime.utc(
  y,
  mo,
  d,
  h,
  mi,
).subtract(const Duration(hours: 5, minutes: 30));

void main() {
  late FincyEngine engine;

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

  Future<int> add(
    int rupees,
    DateTime at, {
    String? payee,
    String? upi,
    String direction = 'debit',
    String bank = 'HDFC',
    String? last4,
    String method = 'upi',
  }) => engine.database
      .into(engine.database.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: rupees * 100,
          direction: direction,
          ledgerClass: direction == 'debit' ? 'spend' : 'income',
          occurredAt: at,
          bank: bank,
          method: method,
          accountLast4: last4 == null ? const Value.absent() : Value(last4),
          counterparty: payee == null ? const Value.absent() : Value(payee),
          upiId: upi == null ? const Value.absent() : Value(upi),
        ),
      );

  final from = ist(2026, 12, 1, 0);
  final to = ist(2027, 1, 1, 0);

  group('what counts', () {
    test('transfers, card bills and exclusions are never spend', () async {
      final day = ist(2026, 12, 3, 10);
      await add(100, day, payee: 'Cafe');
      final own = await add(500, day, payee: 'Me');
      await engine.setTransfer(own, isTransfer: true);
      await add(700, day, payee: 'CRED CLUB');
      final gone = await add(900, day, payee: 'Odd Shop');
      await engine.setExcluded(gone, excluded: true);
      await add(5000, day, payee: 'Employer', direction: 'credit');
      final credit = await add(300, day, payee: 'Me', direction: 'credit');
      await engine.setTransfer(credit, isTransfer: true);
      await engine.reclassify();

      final summary = await engine.periodSummary(from, to);
      expect(summary.spend, const Paise(10000));
      expect(summary.income, const Paise(500000));
      expect(summary.count, 2);
      expect(summary.byCategory.values.fold(0, (a, b) => a + b.value), 10000);
      expect(summary.byDay.fold(0, (a, b) => a + b.value), 10000);

      final top = await engine.topSpends(from, to);
      expect(top.map((t) => t.payee), ['Cafe']);
      final heat = await engine.spendHeatmap(from, to);
      expect(heat.expand((r) => r).fold(0, (a, b) => a + b.value), 10000);
      final cmp = await engine.compare(
        (fromUtc: from, toUtc: to),
        (fromUtc: ist(2026, 11, 1, 0), toUtc: from),
      );
      expect(cmp.a.spend, const Paise(10000));
      expect(cmp.b.spend, const Paise(0));
    });

    test('a user category overrides the stored one', () async {
      final id = await add(100, ist(2026, 12, 3), payee: 'Cafe');
      await engine.setCategory(id, 'health');
      final summary = await engine.periodSummary(from, to);
      expect(summary.byCategory.keys, ['health']);
    });

    test('empty range gives zeros', () async {
      final summary = await engine.periodSummary(from, to);
      expect(summary.spend, const Paise(0));
      expect(summary.count, 0);
      expect(summary.byDay, hasLength(31));
      expect(summary.settled, isTrue);
    });

    test('range edges: from inclusive, to exclusive', () async {
      await add(100, from);
      await add(200, to);
      await add(400, from.subtract(const Duration(minutes: 1)));
      expect((await engine.periodSummary(from, to)).spend, const Paise(10000));
    });
  });

  group('filters', () {
    late int cafe;
    setUp(() async {
      // Thu 3 Dec 10:00 IST, shop, upi, HDFC 1111.
      cafe = await add(
        100,
        ist(2026, 12, 3, 10),
        payee: 'Swiggy',
        last4: '1111',
      );
      // Sat 5 Dec 20:00 IST, person, card, ICICI 2222.
      await add(
        200,
        ist(2026, 12, 5, 20),
        payee: 'Ravi',
        bank: 'ICICI',
        last4: '2222',
        method: 'card',
      );
      // Mon 7 Dec 02:00 IST, person, no account, other.
      await add(400, ist(2026, 12, 7, 2), payee: 'Ravi', method: 'other');
      // Tue 8 Dec 14:00 IST, person.
      await add(800, ist(2026, 12, 8, 14), payee: 'Ravi');
      await engine.setCategory(cafe, 'food');
    });

    Future<int> spend(InsightFilters f) async =>
        (await engine.periodSummary(from, to, filters: f)).spend.value ~/ 100;

    test('category', () async {
      expect(await spend(const InsightFilters(categories: {'food'})), 100);
      expect(
        await spend(const InsightFilters(categories: {'food', 'other'})),
        1500,
      );
    });
    test('payee kind', () async {
      expect(await spend(const InsightFilters(payeeKind: PayeeKind.shop)), 100);
      expect(
        await spend(const InsightFilters(payeeKind: PayeeKind.person)),
        1400,
      );
    });
    test('bank and account; a missing value matches only All', () async {
      expect(await spend(const InsightFilters(bank: 'ICICI')), 200);
      expect(await spend(const InsightFilters(accountLast4: '1111')), 100);
      expect(await spend(const InsightFilters(accountLast4: '9999')), 0);
    });
    test('method', () async {
      expect(
        await spend(const InsightFilters(method: PaymentMethod.card)),
        200,
      );
      expect(
        await spend(const InsightFilters(method: PaymentMethod.other)),
        400,
      );
    });
    test('day kind', () async {
      expect(await spend(const InsightFilters(dayKind: DayKind.weekend)), 200);
      expect(await spend(const InsightFilters(dayKind: DayKind.weekday)), 1300);
    });
    test('day part in IST', () async {
      expect(await spend(const InsightFilters(dayPart: DayPart.morning)), 100);
      expect(
        await spend(const InsightFilters(dayPart: DayPart.afternoon)),
        800,
      );
      expect(await spend(const InsightFilters(dayPart: DayPart.evening)), 200);
      expect(await spend(const InsightFilters(dayPart: DayPart.night)), 400);
    });
    test(
      'the entry predicate agrees with periodSummary on every filter',
      () async {
        await engine.reclassify();
        final entries = await engine.watchLedger().first;
        const all = [
          InsightFilters(categories: {'food'}),
          InsightFilters(payeeKind: PayeeKind.shop),
          InsightFilters(payeeKind: PayeeKind.person),
          InsightFilters(bank: 'ICICI'),
          InsightFilters(accountLast4: '1111'),
          InsightFilters(accountLast4: '9999'),
          InsightFilters(method: PaymentMethod.card),
          InsightFilters(dayKind: DayKind.weekend),
          InsightFilters(dayKind: DayKind.weekday),
          InsightFilters(dayPart: DayPart.morning),
          InsightFilters(dayPart: DayPart.afternoon),
          InsightFilters(dayPart: DayPart.evening),
          InsightFilters(dayPart: DayPart.night),
          InsightFilters(payeeKind: PayeeKind.person, dayKind: DayKind.weekday),
          InsightFilters(),
        ];
        for (final f in all) {
          final summary = await engine.periodSummary(from, to, filters: f);
          final listed = entries.where(
            (e) =>
                e.ledgerClass == LedgerClass.spend &&
                entryMatchesInsightFilters(e, f),
          );
          expect(
            listed.fold(0, (sum, e) => sum + e.amount.value),
            summary.spend.value,
          );
        }
      },
    );
    test('filters combine and also drive compare', () async {
      const f = InsightFilters(
        payeeKind: PayeeKind.person,
        dayKind: DayKind.weekday,
      );
      expect(await spend(f), 1200);
      final cmp = await engine.compare(
        (fromUtc: from, toUtc: to),
        (fromUtc: ist(2026, 11, 1, 0), toUtc: from),
        filters: f,
      );
      expect(cmp.a.spend, const Paise(120000));
    });
    test(
      'day part boundaries 05:59, 06:00, 11:59, 12:00, 17:59, 18:00',
      () async {
        Future<void> at(int h, int m) => add(1, ist(2026, 12, 2, h, m));
        for (final (h, m) in [
          (5, 59),
          (6, 0),
          (11, 59),
          (12, 0),
          (17, 59),
          (18, 0),
        ]) {
          await at(h, m);
        }
        Future<int> n(DayPart p) async => (await engine.periodSummary(
          ist(2026, 12, 2, 0),
          ist(2026, 12, 3, 0),
          filters: InsightFilters(dayPart: p),
        )).count;
        expect(await n(DayPart.night), 1);
        expect(await n(DayPart.morning), 2);
        expect(await n(DayPart.afternoon), 2);
        expect(await n(DayPart.evening), 1);
      },
    );
  });

  group('IST days and bands', () {
    test('byDay splits at IST midnight', () async {
      await add(100, ist(2026, 12, 1, 23, 59));
      await add(200, ist(2026, 12, 2, 0, 0));
      await add(400, ist(2026, 12, 31, 23, 59));
      final summary = await engine.periodSummary(from, to);
      expect(summary.byDay, hasLength(31));
      expect(summary.byDay[0], const Paise(10000));
      expect(summary.byDay[1], const Paise(20000));
      expect(summary.byDay[30], const Paise(40000));
    });

    test('heatmap bands: 05:59 is the last band, 06:00 the first', () async {
      // 7 Dec 2026 is a Monday.
      await add(1, ist(2026, 12, 7, 5, 59));
      await add(2, ist(2026, 12, 7, 6, 0));
      await add(4, ist(2026, 12, 7, 7, 59));
      await add(8, ist(2026, 12, 7, 8, 0));
      await add(16, ist(2026, 12, 7, 23, 59));
      await add(32, ist(2026, 12, 7, 0, 0));
      await add(64, ist(2026, 12, 13, 12, 0)); // Sunday
      final heat = await engine.spendHeatmap(from, to);
      expect(heat, hasLength(7));
      expect(heat.every((r) => r.length == 12), isTrue);
      expect(heat[0][11], const Paise(100));
      expect(heat[0][0], const Paise(600));
      expect(heat[0][1], const Paise(800));
      expect(heat[0][8], const Paise(1600));
      expect(heat[0][9], const Paise(3200));
      expect(heat[6][3], const Paise(6400));
    });
  });

  group('sameDaysLastMonth', () {
    test('days 1..N of the previous month', () {
      final r = sameDaysLastMonth(ist(2026, 12, 3, 9));
      expect(r.fromUtc, ist(2026, 11, 1, 0));
      expect(r.toUtc, ist(2026, 11, 4, 0));
    });
    test('day 1 is one day', () {
      final r = sameDaysLastMonth(ist(2026, 12, 1, 0, 5));
      expect(r.fromUtc, ist(2026, 11, 1, 0));
      expect(r.toUtc, ist(2026, 11, 2, 0));
    });
    test('31st clamps to a 30-day month', () {
      final r = sameDaysLastMonth(ist(2026, 12, 31, 23, 59));
      expect(r.fromUtc, ist(2026, 11, 1, 0));
      expect(r.toUtc, ist(2026, 12, 1, 0));
    });
    test('clamps to 28 and 29 days', () {
      expect(sameDaysLastMonth(ist(2027, 3, 31)).toUtc, ist(2027, 3, 1, 0));
      expect(sameDaysLastMonth(ist(2028, 3, 31)).toUtc, ist(2028, 3, 1, 0));
      expect(sameDaysLastMonth(ist(2028, 3, 31)).fromUtc, ist(2028, 2, 1, 0));
    });
    test('January looks at December of the year before', () {
      final r = sameDaysLastMonth(ist(2027, 1, 2));
      expect(r.fromUtc, ist(2026, 12, 1, 0));
      expect(r.toUtc, ist(2026, 12, 3, 0));
    });
    test('reads the IST day, not the UTC day', () {
      // 20:00 UTC on 30 Nov is already 1 Dec in IST.
      final r = sameDaysLastMonth(DateTime.utc(2026, 11, 30, 20));
      expect(r.fromUtc, ist(2026, 11, 1, 0));
      expect(r.toUtc, ist(2026, 11, 2, 0));
    });
  });

  group('topSpends', () {
    test('groups by merchant then payee, orders by total', () async {
      final day = ist(2026, 12, 3, 10);
      await add(100, day, payee: 'Swiggy');
      final latest = await add(
        150,
        day.add(const Duration(hours: 2)),
        payee: 'SWIGGY LIMITED',
        upi: 'swiggy@icici',
      );
      await add(400, day, payee: 'Ravi Kumar');
      await add(50, day, payee: 'ravi kumar ');
      await add(300, day, upi: 'x@y');
      await add(10, day);
      await add(5000, day, payee: 'Salary Co', direction: 'credit');
      final top = await engine.topSpends(from, to);
      expect(top.first.total, const Paise(45000));
      expect(top.first.count, 2);
      expect(top.first.merchantName, isNull);
      final swiggy = top.singleWhere((t) => t.merchantName != null);
      expect(swiggy.total, const Paise(25000));
      expect(swiggy.count, 2);
      expect(swiggy.latestTxnId, latest);
      expect(swiggy.merchantId, isNotNull);
      expect(swiggy.merchantColor, isNotNull);
      expect(top.first.merchantId, isNull);
      expect(top.first.merchantColor, isNull);
      expect(swiggy.payee, 'SWIGGY LIMITED');
      // The key is what a ledger entry of the group maps to.
      expect(swiggy.key, spendGroupKey(merchantId: swiggy.merchantId));
      expect(top.first.key, spendGroupKey(counterparty: ' RAVI kumar'));
      expect(spendGroupKey(upiId: 'X@Y '), 'p:x@y');
      expect(spendGroupKey(), 'p:unknown');
      expect(top.map((t) => t.total.value), [45000, 30000, 25000, 1000]);
      expect(top[1].payee, 'x@y');
      expect(top[3].payee, 'Unknown');
    });

    test('limit, ties by count then payee, same-time latest by id', () async {
      final day = ist(2026, 12, 3, 10);
      await add(100, day, payee: 'Beta');
      await add(50, day, payee: 'Alpha');
      await add(50, day, payee: 'Alpha');
      await add(100, day, payee: 'Gamma');
      final first = await add(10, day, payee: 'Delta');
      final second = await add(10, day, payee: 'Delta');
      final all = await engine.topSpends(from, to, limit: 10);
      // Alpha: 100 in 2 payments beats Beta and Gamma (100 in 1 each).
      expect(all.map((t) => t.payee), ['Alpha', 'Beta', 'Gamma', 'Delta']);
      expect(all.last.latestTxnId, second);
      expect(second, greaterThan(first));
      expect(await engine.topSpends(from, to, limit: 2), hasLength(2));
      expect(await engine.topSpends(from, to, limit: 0), isEmpty);
    });

    test('an older row does not replace the latest', () async {
      final late = await add(100, ist(2026, 12, 9), payee: 'Cafe');
      await add(100, ist(2026, 12, 2), payee: 'Cafe');
      final top = await engine.topSpends(from, to);
      expect(top.single.latestTxnId, late);
    });
  });

  group('compare', () {
    test('summaries and per-category deltas', () async {
      final a = await add(500, ist(2026, 12, 2), payee: 'Swiggy');
      await engine.setCategory(a, 'food');
      final b = await add(200, ist(2026, 12, 3), payee: 'Cab');
      await engine.setCategory(b, 'transport');
      final c = await add(300, ist(2026, 11, 2), payee: 'Swiggy');
      await engine.setCategory(c, 'food');
      final d = await add(100, ist(2026, 11, 3), payee: 'Mall');
      await engine.setCategory(d, 'shopping');
      final cmp = await engine.compare(
        (fromUtc: from, toUtc: to),
        (fromUtc: ist(2026, 11, 1, 0), toUtc: from),
      );
      expect(cmp.a.spend, const Paise(70000));
      expect(cmp.b.spend, const Paise(40000));
      expect(cmp.categoryDeltas, {
        'food': const Paise(20000),
        'transport': const Paise(20000),
        'shopping': const Paise(-10000),
      });
    });
  });

  test('settled mirrors isSettled', () async {
    await add(100, ist(2026, 12, 2));
    expect((await engine.periodSummary(from, to)).settled, isTrue);
    // Added after the first read: no classification row yet.
    await add(200, ist(2026, 12, 3));
    expect(await engine.isSettled(), isFalse);
    final open = await engine.periodSummary(from, to);
    expect(open.settled, isFalse);
    expect(open.spend, const Paise(30000));
    await engine.reclassify();
    expect((await engine.periodSummary(from, to)).settled, isTrue);
  });
}
