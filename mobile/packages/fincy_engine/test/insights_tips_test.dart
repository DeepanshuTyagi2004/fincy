import 'dart:io';

import 'package:drift/drift.dart'
    show QueryExecutor, Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show ScanIntentsCompanion, TransactionsCompanion;
import 'package:test/test.dart';

import 'support.dart';

/// Salary cycles and savings tips over synthetic ledgers. "Now" is Tuesday
/// 2026-12-08 12:00 UTC, so a row `daysAgo` days back keeps the same clock
/// time (17:30 IST) unless [add] is given an IST hour.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime.utc(2026, 12, 8, 12);
  late FincyEngine engine;

  Future<FincyEngine> open([QueryExecutor? executor]) => FincyEngine.open(
    executor: executor ?? NativeDatabase.memory(),
    parserBundleJson: bundleJson(),
    merchantsJson: merchantsJson(),
    shopWordsJson: shopWordsJson(),
    fingerprintKey: List<int>.generate(32, (i) => i),
  );

  setUp(() async => engine = await open());
  tearDown(() => engine.close());

  /// A row [daysAgo] days before [now]; [istHour] sets the IST wall clock.
  Future<int> add(
    FincyEngine e,
    int daysAgo,
    int rupees,
    String payee, {
    bool credit = false,
    int? istHour,
  }) {
    var at = now.subtract(Duration(days: daysAgo));
    if (istHour != null) {
      at = DateTime.utc(
        at.year,
        at.month,
        at.day,
        istHour,
        0,
      ).subtract(const Duration(hours: 5, minutes: 30));
    }
    return e.database
        .into(e.database.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: rupees * 100,
            direction: credit ? 'credit' : 'debit',
            ledgerClass: credit ? 'income' : 'spend',
            occurredAt: at,
            bank: 'HDFC',
            method: 'upi',
            counterparty: Value(payee),
          ),
        );
  }

  /// Classifies rows added since the last read, as an import would, then
  /// reads the tips.
  Future<SavingsReport> read([FincyEngine? e]) async {
    final target = e ?? engine;
    await target.reclassify();
    return target.savingsTips(now);
  }

  /// Gives the ledger an old row so the history rule is met.
  Future<void> history(int daysAgo) => add(engine, daysAgo, 10, 'Chaayos');

  Future<List<SavingsTip>> tipsOf(TipKind kind) async => [
    for (final t in (await read()).tips)
      if (t.kind == kind) t,
  ];

  group('history', () {
    test('under four weeks of ledger gives no tips and no rate', () async {
      await history(20);
      for (var i = 1; i <= 6; i++) {
        await add(engine, i, 400, 'Swiggy');
      }
      final report = await read();
      expect(report.settled, isTrue);
      expect(report.tips, isEmpty);
      expect(report.totalMonthly.value, 0);
      expect(report.savingsRate, isNull);
      expect(report.couldReach, isNull);
    });

    test('an empty ledger gives no tips', () async {
      expect((await read()).tips, isEmpty);
    });

    test('nothing is offered while the ledger is not settled', () async {
      await history(60);
      await engine.monthSummary(2026, 12); // classifies once
      await add(engine, 2, 400, 'Swiggy'); // a row with no classification
      final report = await engine.savingsTips(now);
      expect(report.settled, isFalse);
      expect(report.tips, isEmpty);
      expect(report.savingsRate, isNull);
    });
  });

  group('food delivery and late night', () {
    test('four daytime orders fire; three stay silent', () async {
      await history(60);
      for (var i = 1; i <= 3; i++) {
        await add(engine, i * 3, 400, 'Swiggy', istHour: 13);
      }
      expect(await tipsOf(TipKind.foodDelivery), isEmpty);
      await add(engine, 12, 400, 'Zomato', istHour: 13);
      final tip = (await tipsOf(TipKind.foodDelivery)).single;
      expect(tip.id, 'foodDelivery:delivery');
      expect(tip.facts, {'count': 4, 'totalPaise': 160000});
      expect(tip.evidenceTxnIds, hasLength(4));
      // 25% of 1600 over 28 days, scaled to 30 days.
      expect(tip.monthlySaving.value, 160000 * 25 ~/ 100 * 30 ~/ 28);
    });

    test(
      'late-night orders form their own tip and leave the food one',
      () async {
        await history(60);
        for (var i = 1; i <= 2; i++) {
          await add(engine, i * 3, 300, 'Swiggy', istHour: 23);
        }
        expect(await tipsOf(TipKind.lateNight), isEmpty);
        await add(engine, 9, 300, 'Swiggy', istHour: 2); // 02:00 IST
        for (var i = 1; i <= 4; i++) {
          await add(engine, i * 2, 300, 'Swiggy', istHour: 13);
        }
        final late = (await tipsOf(TipKind.lateNight)).single;
        expect(late.facts['count'], 3);
        expect(late.monthlySaving.value, 90000 * 50 ~/ 100 * 30 ~/ 28);
        final food = (await tipsOf(TipKind.foodDelivery)).single;
        expect(food.facts['count'], 4);
      },
    );

    test('an order older than four weeks is not counted', () async {
      await history(90);
      for (var i = 0; i < 4; i++) {
        await add(engine, 40 + i, 400, 'Swiggy', istHour: 13);
      }
      expect(await tipsOf(TipKind.foodDelivery), isEmpty);
    });
  });

  group('small payments', () {
    test('twelve under Rs 100 fire, eleven stay silent', () async {
      await history(60);
      for (var i = 1; i <= 11; i++) {
        await add(engine, i, 50, 'Chaayos');
      }
      expect(await tipsOf(TipKind.smallPayments), isEmpty);
      await add(engine, 12, 50, 'Chaayos');
      final tip = (await tipsOf(TipKind.smallPayments)).single;
      expect(tip.subject, 'under100');
      expect(tip.facts, {'count': 12, 'totalPaise': 60000});
      expect(tip.evidenceTxnIds, hasLength(12));
    });

    test('a saving under Rs 100 a month is dropped', () async {
      await history(60);
      for (var i = 1; i <= 12; i++) {
        await add(engine, i, 5, 'Chaayos');
      }
      expect(await tipsOf(TipKind.smallPayments), isEmpty);
    });
  });

  group('subscriptions', () {
    test(
      'a paid-up monthly subscription fires with every payment as evidence',
      () async {
        for (final d in [5, 35, 65, 95]) {
          await add(engine, d, 499, 'Netflix');
        }
        final tip = (await tipsOf(TipKind.subscription)).single;
        expect(tip.id, 'subscription:netflix');
        expect(tip.monthlySaving.value, 49900);
        expect(tip.evidenceTxnIds, hasLength(4));
        expect(tip.facts['months'], 4);
      },
    );

    test('a subscription tip names the payee as the ledger does', () async {
      for (final d in [5, 35, 65, 95]) {
        final id = await add(engine, d, 499, 'ACME Fitness Club');
        await engine.setCategory(id, 'subscriptions');
      }
      final tip = (await tipsOf(TipKind.subscription)).single;
      expect(tip.id, 'subscription:acme fitness club');
      expect(tip.label, 'ACME Fitness Club');
    });

    test('the evidence is the payments "seen in N months" counts', () async {
      for (final d in [5, 35, 65, 95]) {
        await add(engine, d, 499, 'Netflix');
      }
      // A one-off at another amount is not counted.
      final odd = await add(engine, 20, 999, 'Netflix');
      final tip = (await tipsOf(TipKind.subscription)).single;
      expect(tip.facts['months'], 4);
      expect(tip.evidenceTxnIds, hasLength(4));
      expect(tip.evidenceTxnIds, isNot(contains(odd)));
    });

    test('a subscription named only by a scan is a tip with its own '
        'payments as evidence', () async {
      final days = [5, 35, 65, 95];
      final ids = [
        for (final d in days)
          await engine.database
              .into(engine.database.transactions)
              .insert(
                TransactionsCompanion.insert(
                  amountPaise: 49900,
                  direction: 'debit',
                  ledgerClass: 'spend',
                  occurredAt: now.subtract(Duration(days: d)),
                  bank: 'HDFC',
                  method: 'upi',
                ),
              ),
      ];
      for (final id in ids) {
        await engine.setCategory(id, 'subscriptions');
      }
      // Classified first: a rescan drops a scan match with no UPI id.
      await engine.reclassify();
      for (final (i, id) in ids.indexed) {
        await engine.database
            .into(engine.database.scanIntents)
            .insert(
              ScanIntentsCompanion.insert(
                pa: 'ott@okbank',
                pn: const Value('Ott Plus'),
                scannedAt: now.subtract(Duration(days: days[i])),
                matchedTxnId: Value(id),
              ),
            );
      }
      final tip = (await engine.savingsTips(now)).tips.single;
      expect(tip.kind, TipKind.subscription);
      expect(tip.id, 'subscription:ott@okbank');
      expect(tip.evidenceTxnIds, unorderedEquals(ids));
    });

    test(
      'a recurring payee whose payments are all excluded is no tip',
      () async {
        final ids = <int>[
          for (final d in [5, 35, 65, 95]) await add(engine, d, 499, 'Netflix'),
        ];
        await read();
        for (final id in ids) {
          await engine.setExcluded(id, excluded: true);
        }
        expect(await tipsOf(TipKind.subscription), isEmpty);
      },
    );

    test('a lapsed subscription and a rent payment stay silent', () async {
      for (final d in [45, 75, 105, 135]) {
        await add(engine, d, 499, 'Netflix');
      }
      for (final d in [5, 35, 65, 95]) {
        await add(engine, d, 20000, 'Landlord Rent');
      }
      await engine.upsertRule('landlord rent', 'rent');
      expect(await tipsOf(TipKind.subscription), isEmpty);
    });

    test('a subscription is not also a small payment', () async {
      for (final d in [5, 35, 65, 95]) {
        await add(engine, d, 49, 'Netflix');
      }
      for (var i = 1; i <= 8; i++) {
        await add(engine, i, 50, 'Chaayos');
      }
      expect(await tipsOf(TipKind.smallPayments), isEmpty);
    });
  });

  group('weekends', () {
    // 2026-12-08 is a Tuesday: 2, 3, 9, 10, 16 and 17 days back are weekends.
    const weekendDays = [2, 3, 9, 10, 16, 17];
    const weekdayDays = [1, 4, 7, 8, 11, 14];

    test('weekend days that cost far more than weekdays fire', () async {
      await history(60);
      for (final d in weekendDays) {
        await add(engine, d, 2000, 'Chaayos');
      }
      for (final d in weekdayDays) {
        await add(engine, d, 200, 'Chaayos');
      }
      final tip = (await tipsOf(TipKind.weekendSpend)).single;
      expect(tip.facts, {'weekendPaise': 1200000, 'weekdayPaise': 120000});
      // 25% of (12000 - 1200 * 8 / 20) rupees, scaled to 30 days.
      expect(tip.monthlySaving.value, 1152000 * 25 ~/ 100 * 30 ~/ 28);
    });

    test('equal weekend and weekday spend, or too few, is silent', () async {
      await history(60);
      for (final d in weekendDays.take(5)) {
        await add(engine, d, 2000, 'Chaayos');
      }
      expect(await tipsOf(TipKind.weekendSpend), isEmpty);
      await add(engine, weekendDays.last, 200, 'Chaayos');
      for (var d = 4; d < 28; d++) {
        if (!weekendDays.contains(d)) await add(engine, d, 2000, 'Chaayos');
      }
      expect(await tipsOf(TipKind.weekendSpend), isEmpty);
    });
  });

  group('category above average', () {
    Future<void> shopping(List<int> daysAgo) async {
      for (final d in daysAgo) {
        await add(engine, d, 1000, 'Myntra');
      }
    }

    test('three payments against a quiet three months fire', () async {
      await shopping([130, 100, 70, 40, 3, 6, 9]);
      final tip = (await tipsOf(TipKind.categoryAboveAverage)).single;
      expect(tip.id, 'categoryAboveAverage:shopping');
      expect(tip.facts, {
        'totalPaise': 300000,
        'averagePaise': 100000,
        'count': 3,
      });
      expect(tip.monthlySaving.value, 200000 * 50 ~/ 100 * 30 ~/ 28);
    });

    test('too little history, too few payments or no earlier spend', () async {
      await shopping([100, 70, 40, 3, 6, 9]); // 100 days is under 112
      expect(await tipsOf(TipKind.categoryAboveAverage), isEmpty);
      await shopping([130]);
      expect(await tipsOf(TipKind.categoryAboveAverage), hasLength(1));
    });

    test('two payments, or a new category, stay silent', () async {
      await history(130);
      await shopping([40, 3, 6]); // only two in the latest window
      expect(await tipsOf(TipKind.categoryAboveAverage), isEmpty);
      await add(engine, 9, 1000, 'Zomato'); // food has no earlier spend
      expect(await tipsOf(TipKind.categoryAboveAverage), isEmpty);
    });

    test('fixed categories are never a tip', () async {
      await history(130);
      await engine.upsertRule('landlord', 'rent');
      for (final d in [100, 70, 40]) {
        await add(engine, d, 1000, 'Landlord');
      }
      for (final d in [3, 6, 9]) {
        await add(engine, d, 5000, 'Landlord');
      }
      expect(await tipsOf(TipKind.categoryAboveAverage), isEmpty);
    });
  });

  group('cabs against metro', () {
    test('cab rides and a cheaper metro ride fire', () async {
      await history(60);
      for (var i = 1; i <= 4; i++) {
        await add(engine, i, 300, 'Uber');
      }
      expect(await tipsOf(TipKind.cabsVsMetro), isEmpty); // no metro yet
      await add(engine, 5, 40, 'DMRC');
      expect(await tipsOf(TipKind.cabsVsMetro), isEmpty); // one metro ride
      await add(engine, 6, 40, 'DMRC');
      final tip = (await tipsOf(TipKind.cabsVsMetro)).single;
      expect(tip.facts, {
        'cabCount': 4,
        'cabFarePaise': 30000,
        'metroCount': 2,
        'metroFarePaise': 4000,
      });
      expect(tip.evidenceTxnIds, hasLength(6));
      expect(tip.monthlySaving.value, 26000 * 4 * 25 ~/ 100 * 30 ~/ 28);
    });

    test(
      'a metro dearer than a cab and too few cab rides are silent',
      () async {
        await history(60);
        for (var i = 1; i <= 3; i++) {
          await add(engine, i, 300, 'Uber');
        }
        await add(engine, 5, 40, 'DMRC');
        await add(engine, 6, 40, 'DMRC');
        expect(await tipsOf(TipKind.cabsVsMetro), isEmpty); // three rides
        final cheap = await open();
        await add(cheap, 60, 10, 'Chaayos');
        for (var i = 1; i <= 4; i++) {
          await add(cheap, i, 30, 'Uber');
        }
        await add(cheap, 5, 500, 'DMRC');
        await add(cheap, 6, 500, 'DMRC');
        final report = await read(cheap);
        expect(
          report.tips.where((t) => t.kind == TipKind.cabsVsMetro),
          isEmpty,
        );
        await cheap.close();
      },
    );
  });

  group('salary', () {
    /// Three salaries 30 days apart (95, 65 and 35 days back).
    Future<void> payDays({
      required int firstWeek,
      required int laterWeek,
    }) async {
      for (final d in [95, 65, 35]) {
        await add(engine, d, 50000, 'ACME Corp', credit: true);
        await add(engine, d - 1, firstWeek, 'Chaayos');
        for (final later in [10, 17, 24]) {
          await add(engine, d - later, laterWeek, 'Chaayos');
        }
      }
    }

    test('cycles list payer, amount and four weeks of spend', () async {
      await payDays(firstWeek: 5000, laterWeek: 500);
      await add(engine, 5, 50000, 'ACME Corp', credit: true); // not over yet
      final cycles = await engine.salaryCycles(nowUtc: now);
      expect(cycles, hasLength(3));
      expect(cycles.first.payer, 'ACME Corp');
      expect(cycles.first.amount.value, 5000000);
      expect(cycles.first.creditedAt, now.subtract(const Duration(days: 95)));
      expect(
        [for (final w in cycles.first.weekSpend) w.value],
        [500000, 50000, 50000, 50000],
      );
      expect(cycles.last.creditedAt, now.subtract(const Duration(days: 35)));
      final later = await engine.salaryCycles(
        nowUtc: now.add(const Duration(days: 30)),
      );
      expect(later, hasLength(4));
    });

    test('only regular, large, steady credits count', () async {
      await add(engine, 95, 50000, 'Acme', credit: true);
      await add(engine, 65, 50000, 'ACME', credit: true); // same payer
      await add(engine, 35, 90000, 'Acme', credit: true); // 80% off median
      await add(engine, 90, 5000, 'Pocket Money', credit: true);
      await add(engine, 60, 5000, 'Pocket Money', credit: true); // too small
      await add(engine, 80, 60000, 'Bonus Ltd', credit: true); // only one
      await add(engine, 70, 60000, 'Quick Ltd', credit: true);
      await add(engine, 60, 60000, 'Quick Ltd', credit: true); // 10 days apart
      final cycles = await engine.salaryCycles(nowUtc: now);
      expect([for (final c in cycles) c.payer], ['Acme', 'ACME']);
    });

    test('a credit with no name still counts by its UPI id', () async {
      for (final d in [95, 65]) {
        await engine.database
            .into(engine.database.transactions)
            .insert(
              TransactionsCompanion.insert(
                amountPaise: 6000000,
                direction: 'credit',
                ledgerClass: 'income',
                occurredAt: now.subtract(Duration(days: d)),
                bank: 'HDFC',
                method: 'upi',
                upiId: const Value('pay@acme'),
              ),
            );
      }
      final cycles = await engine.salaryCycles(nowUtc: now);
      expect(cycles.map((c) => c.payer), ['pay@acme', 'pay@acme']);
    });

    test('cycles are judged against the real clock by default', () async {
      final today = DateTime.now().toUtc();
      for (final d in [120, 90]) {
        await engine.database
            .into(engine.database.transactions)
            .insert(
              TransactionsCompanion.insert(
                amountPaise: 6000000,
                direction: 'credit',
                ledgerClass: 'income',
                occurredAt: today.subtract(Duration(days: d)),
                bank: 'HDFC',
                method: 'upi',
                counterparty: const Value('Acme'),
              ),
            );
      }
      expect(await engine.salaryCycles(), hasLength(2));
    });

    test('a credit with neither name nor UPI id is skipped', () async {
      await engine.database
          .into(engine.database.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: 6000000,
              direction: 'credit',
              ledgerClass: 'income',
              occurredAt: now.subtract(const Duration(days: 60)),
              bank: 'HDFC',
              method: 'upi',
            ),
          );
      expect(await engine.salaryCycles(nowUtc: now), isEmpty);
    });

    test('a heavy first week fires; an even month stays silent', () async {
      await payDays(firstWeek: 5000, laterWeek: 500);
      final tip = (await tipsOf(TipKind.afterSalaryWeek)).single;
      expect(tip.id, 'afterSalaryWeek:salaryWeek');
      expect(tip.facts, {
        'cycles': 3,
        'firstWeekPaise': 500000,
        'laterWeekPaise': 50000,
      });
      expect(tip.monthlySaving.value, 450000 * 25 ~/ 100);
      expect(tip.evidenceTxnIds, hasLength(3));
    });

    test('the first week is 7 IST days from the credit day', () async {
      // Credits at 23:00 IST. A payment that morning counts (the day is the
      // credit day); one at 00:00 IST on the 7th day after is 1 hour
      // short of 7 x 24 hours later, but already in the second week.
      for (final d in [95, 65, 35]) {
        await add(engine, d, 50000, 'ACME Corp', credit: true, istHour: 23);
        await add(engine, d, 5000, 'Chaayos', istHour: 8);
        await add(engine, d - 7, 5000, 'Chaayos', istHour: 0);
        for (final later in [10, 17, 24]) {
          await add(engine, d - later, 500, 'Chaayos');
        }
      }
      final cycles = await engine.salaryCycles(nowUtc: now);
      expect(cycles.first.weekSpend.first.value, 500000);
      final tip = (await tipsOf(TipKind.afterSalaryWeek)).single;
      expect(tip.facts['firstWeekPaise'], 500000);
      expect(tip.evidenceTxnIds, hasLength(3));
    });

    test('an even month after salary has no tip', () async {
      await payDays(firstWeek: 500, laterWeek: 500);
      expect(await tipsOf(TipKind.afterSalaryWeek), isEmpty);
    });

    test('one salary is not a pattern', () async {
      await history(95);
      await add(engine, 35, 50000, 'ACME Corp', credit: true);
      await add(engine, 34, 5000, 'Chaayos');
      expect(await tipsOf(TipKind.afterSalaryWeek), isEmpty);
    });
  });

  group('transfers never count', () {
    test('a month of self-transfers and card bills gives nothing', () async {
      await history(60);
      final ids = <int>[];
      for (var i = 1; i <= 12; i++) {
        ids.add(await add(engine, i, 50, 'Chaayos'));
      }
      for (var i = 1; i <= 5; i++) {
        ids.add(await add(engine, i, 400, 'Swiggy', istHour: 13));
      }
      for (final id in ids) {
        await engine.setTransfer(id, isTransfer: true);
      }
      await add(engine, 4, 90000, 'HDFC CREDIT CARD');
      await add(engine, 20, 60000, 'Own Savings', credit: true);
      final report = await read();
      expect(report.tips, isEmpty);
      expect(report.totalMonthly.value, 0);
    });

    test('an excluded payment is not a tip', () async {
      await history(60);
      for (var i = 1; i <= 4; i++) {
        final id = await add(engine, i, 400, 'Swiggy', istHour: 13);
        await engine.setExcluded(id, excluded: true);
      }
      expect(await tipsOf(TipKind.foodDelivery), isEmpty);
    });
  });

  group('totals and rate', () {
    Future<void> netflix() async {
      for (final d in [5, 35, 65, 95]) {
        await add(engine, d, 499, 'Netflix');
      }
    }

    test('tips are ranked and summed; rate comes from last month', () async {
      await netflix();
      for (var i = 1; i <= 5; i++) {
        await add(engine, i, 400, 'Swiggy', istHour: 13);
      }
      await add(engine, 25, 100000, 'ACME Corp', credit: true); // 13 Nov
      await add(engine, 20, 60000, 'Landlord'); // 18 Nov
      final report = await read();
      final savings = [for (final t in report.tips) t.monthlySaving.value];
      expect(savings, hasLength(2));
      expect(savings, [...savings]..sort((a, b) => b.compareTo(a)));
      expect(report.totalMonthly.value, savings.reduce((a, b) => a + b));
      // Income 100000, spend 60000 + 499 (Netflix on 3 Nov) in November.
      expect(report.savingsRate, 40);
      expect(
        report.couldReach,
        ((3950100 + report.totalMonthly.value) * 100 / 10000000).round(),
      );
    });

    test('a payment behind two tips counts once in the total', () async {
      await history(60);
      // Twelve small weekend payments: a small-payments and a weekend tip.
      for (final d in [2, 2, 3, 3, 9, 9, 10, 10, 16, 17, 23, 24]) {
        await add(engine, d, 90, 'Chaayos');
      }
      final tips = (await read()).tips;
      expect(tips.map((t) => t.kind).toSet(), {
        TipKind.smallPayments,
        TipKind.weekendSpend,
      });
      final each = tips.first.monthlySaving.value;
      expect(tips.last.monthlySaving.value, each);
      expect((await read()).totalMonthly.value, each);
      expect(combinedSaving(tips).value, each);
    });

    test('could reach is capped at 100', () async {
      // Netflix on 3 Dec, 4 Oct, 4 Sep and 5 Aug: none in November.
      for (final d in [5, 65, 95, 125]) {
        await add(engine, d, 499, 'Netflix');
      }
      await add(engine, 25, 1000, 'ACME Corp', credit: true);
      final report = await read();
      expect(report.savingsRate, 100);
      expect(report.totalMonthly.value, 49900);
      expect(report.couldReach, 100); // 100% + 49.9% capped
    });

    test('rate is hidden when last month had no income', () async {
      await netflix();
      final report = await read();
      expect(report.tips, isNotEmpty);
      expect(report.savingsRate, isNull);
      expect(report.couldReach, isNull);
    });

    test('the rate in January looks at December of the year before', () async {
      final january = DateTime.utc(2027, 1, 10, 12);
      await engine.database
          .into(engine.database.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: 1000000,
              direction: 'credit',
              ledgerClass: 'income',
              occurredAt: DateTime.utc(2026, 12, 15, 6),
              bank: 'HDFC',
              method: 'upi',
              counterparty: const Value('ACME Corp'),
            ),
          );
      expect((await engine.savingsTips(january)).savingsRate, 100);
    });
  });

  group('dismissals', () {
    Future<void> netflix(FincyEngine e) async {
      for (final d in [5, 35, 65, 95]) {
        await add(e, d, 499, 'Netflix');
      }
    }

    test('a dismissed tip leaves the list and the total', () async {
      await netflix(engine);
      final before = await read();
      expect(before.tips.single.id, 'subscription:netflix');
      await engine.dismissTip('subscription:netflix');
      await engine.dismissTip('subscription:netflix'); // twice is fine
      final after = await read();
      expect(after.tips, isEmpty);
      expect(after.totalMonthly.value, 0);
      // More Netflix payments do not bring it back.
      await add(engine, 2, 499, 'Netflix');
      expect((await read()).tips, isEmpty);
    });

    test('the report counts the dismissals of the IST month', () async {
      await netflix(engine);
      Future<void> dismiss(String id, DateTime at) =>
          engine.dismissTip(id, nowUtc: at);
      // 1 Dec 00:00 IST is 30 Nov 18:30 UTC.
      await dismiss('a', DateTime.utc(2026, 11, 30, 18, 29));
      await dismiss('b', DateTime.utc(2026, 11, 30, 18, 30));
      await dismiss('subscription:netflix', DateTime.utc(2026, 12, 9));
      // Twice is one place, kept at its first date.
      await dismiss('a', DateTime.utc(2026, 12, 9));
      Future<int> used(DateTime now) async =>
          (await engine.savingsTips(now)).dismissedThisMonth;
      expect(await used(DateTime.utc(2026, 12, 31, 18, 29)), 2);
      // 1 Jan 00:00 IST: the places are free again, the tips stay gone.
      final january = await engine.savingsTips(
        DateTime.utc(2026, 12, 31, 18, 30),
      );
      expect(january.dismissedThisMonth, 0);
      expect(january.tips.map((t) => t.id), isNot(contains('b')));
    });

    test('a dismissal survives closing and reopening the ledger', () async {
      final dir = Directory.systemTemp.createTempSync('fincy_tips');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/ledger.db');
      final first = await open(NativeDatabase(file));
      await netflix(first);
      await first.dismissTip('subscription:netflix');
      await first.close();
      final second = await open(NativeDatabase(file));
      expect((await read(second)).tips, isEmpty);
      await second.close();
    });

    test('wipe forgets dismissals', () async {
      await netflix(engine);
      await engine.dismissTip('subscription:netflix');
      await engine.wipe();
      expect(
        await engine.database.select(engine.database.tipDismissals).get(),
        isEmpty,
      );
      await netflix(engine);
      expect((await read()).tips, hasLength(1));
    });
  });
}
