import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show ScanIntentsCompanion, TransactionsCompanion;
import 'package:test/test.dart';

import 'support.dart';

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
  }) => engine.database
      .into(engine.database.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: rupees * 100,
          direction: direction,
          ledgerClass: direction == 'debit' ? 'spend' : 'income',
          occurredAt: at,
          bank: 'HDFC',
          method: 'upi',
          counterparty: payee == null ? const Value.absent() : Value(payee),
          upiId: upi == null ? const Value.absent() : Value(upi),
        ),
      );

  group('rules', () {
    test('upsert, list, replace and remove', () async {
      expect(await engine.rules(), isEmpty);
      await engine.upsertRule('  Swiggy ', 'food');
      await engine.upsertRule('zomato@icici', 'food');
      await engine.upsertRule('swiggy', 'groceries');
      final rules = await engine.rules();
      expect(rules.map((r) => r.pattern), ['swiggy', 'zomato@icici']);
      expect(rules.first.category, 'groceries');
      expect(rules.first.source, 'you');
      await engine.removeRule('SWIGGY');
      expect((await engine.rules()).single.pattern, 'zomato@icici');
    });

    test('rejects empty pattern or category', () async {
      expect(() => engine.upsertRule(' ', 'food'), throwsArgumentError);
      expect(() => engine.upsertRule('a', ' '), throwsArgumentError);
    });

    test('ledger entries carry the rule category, UPI id first', () async {
      final t = DateTime.utc(2026, 11, 5);
      await add(100, t, payee: 'Swiggy', upi: 'swiggy@icici');
      await add(200, t, payee: 'Cafe');
      await add(300, t, payee: 'Other Shop');
      await add(400, t, upi: 'x@y');
      await engine.upsertRule('swiggy', 'food');
      await engine.upsertRule('swiggy@icici', 'groceries');
      await engine.upsertRule('cafe', 'food');
      final entries = await engine.watchLedger().first;
      final byAmount = {
        for (final e in entries) e.amount.value ~/ 100: e.category,
      };
      expect(byAmount, {
        100: 'groceries',
        200: 'food',
        300: defaultCategory,
        400: defaultCategory,
      });
    });

    test(
      'a rule also matches the recognised shop name, exact text first',
      () async {
        final t = DateTime.utc(2026, 11, 5);
        await add(100, t, payee: 'SWIGGY PVT LTD FOOD2');
        await add(200, t, payee: 'SWIGGY LIMITED');
        await add(300, t, payee: 'Swiggy', upi: 'swiggy@icici');
        await add(400, t, payee: 'Swiggy Instamart');
        await engine.upsertRule('swiggy limited', 'groceries');
        await engine.upsertRule('swiggy@icici', 'health');
        await engine.upsertRule('Swiggy', 'travel');
        final byAmount = {
          for (final e in await engine.watchLedger().first)
            e.amount.value ~/ 100: (e.category, e.categorySource),
        };
        expect(byAmount[100], ('travel', CategorySource.userRule));
        expect(byAmount[200]!.$1, 'groceries');
        expect(byAmount[300]!.$1, 'health');
        // Another shop of the same brand is not the one named.
        expect(byAmount[400]!.$1, isNot('travel'));
      },
    );

    test('a payment read after the rule takes it by shop name', () async {
      await engine.close();
      // The quick classify of new payments only, never the full one.
      engine = await openTestEngine(
        fullClassifyDelay: const Duration(hours: 1),
      );
      final at = DateTime.utc(2026, 12, 5, 10);
      await engine.ingest([smsOf('Rs 100.00 debited from A/c XX1111', at)]);
      await engine.upsertRule('Swiggy', 'travel');
      final card = loadFixtures().firstWhere(
        (f) => f['name'] == 'hdfc_card_spent_lower',
      );
      await engine.ingest([smsFromFixture(card)]);
      final entry = (await engine.watchLedger().first).firstWhere(
        (e) => e.counterparty == 'SWIGGY PVT LTD FOOD2',
      );
      expect(entry.category, 'travel');
    });

    test('the corrected payment and others of the shop give way', () async {
      final now = DateTime.utc(2026, 11, 5, 12);
      final first = await add(100, now, payee: 'SWIGGY PVT LTD FOOD2');
      await add(200, now, payee: 'SWIGGY LIMITED');
      await engine.reclassify();
      await engine.setCategory(first, 'food');
      await engine.upsertRule(
        'Swiggy',
        'travel',
        handledTxnId: first,
        now: () => now,
      );
      final entries = await engine.watchLedger().first;
      expect(entries.map((e) => e.category), ['travel', 'travel']);
      final handled = await engine.database
          .select(engine.database.paymentPrompts)
          .get();
      expect(handled, hasLength(2));
    });

    test('messy payee and UPI id whitespace still match the rule', () async {
      final t = DateTime.utc(2026, 11, 5);
      await add(100, t, payee: '  Swiggy   Instamart ');
      await add(200, t, upi: 'Shop@Icici');
      await engine.upsertRule('swiggy instamart', 'groceries');
      await engine.upsertRule(' shop@icici ', 'food');
      final byAmount = {
        for (final e in await engine.watchLedger().first)
          e.amount.value ~/ 100: e.category,
      };
      expect(byAmount, {100: 'groceries', 200: 'food'});
    });

    test('categories are lower-cased', () async {
      await engine.upsertRule('cafe', ' Food ');
      expect((await engine.rules()).single.category, 'food');
      await engine.setBudget(category: 'Food', monthlyPaise: 100);
      expect((await engine.budgets()).single.category, 'food');
    });

    test('removing a missing rule or budget is a no-op', () async {
      await engine.removeRule('nobody');
      await engine.setBudget(category: 'none', monthlyPaise: 0);
      expect(await engine.rules(), isEmpty);
      expect(await engine.budgets(), isEmpty);
    });

    test('ledger stream re-emits when a rule changes', () async {
      await add(100, DateTime.utc(2026, 11, 5), payee: 'Cafe');
      final emissions = engine.watchLedger().map((l) => l.single.category);
      final expectation = expectLater(
        emissions,
        emitsInOrder(['other', 'food']),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await engine.upsertRule('cafe', 'food');
      await expectation;
    });
  });

  group('budgets', () {
    test('set, replace, list, remove', () async {
      expect(await engine.budgets(), isEmpty);
      await engine.setBudget(monthlyPaise: 5000000);
      await engine.setBudget(category: 'food', monthlyPaise: 100000);
      await engine.setBudget(category: ' food ', monthlyPaise: 200000);
      var list = await engine.budgets();
      expect(list.map((b) => b.category), [null, 'food']);
      expect(list.last.monthlyLimit, const Paise(200000));
      await engine.setBudget(category: 'food', monthlyPaise: 0);
      list = await engine.budgets();
      expect(list.single.category, isNull);
    });

    test('rejects bad input', () {
      expect(() => engine.setBudget(monthlyPaise: -1), throwsArgumentError);
      expect(
        () => engine.setBudget(category: ' ', monthlyPaise: 1),
        throwsArgumentError,
      );
      expect(() => engine.budgetUsage(2026, 13), throwsArgumentError);
    });

    test('usage counts only debits in the IST month', () async {
      await engine.setBudget(monthlyPaise: 100000);
      await engine.setBudget(category: 'food', monthlyPaise: 10000);
      await engine.setBudget(category: 'travel', monthlyPaise: 10000);
      await engine.upsertRule('cafe', 'food');
      // 2026-11-30 19:00 UTC is 2026-12-01 00:30 IST: December.
      await add(120, DateTime.utc(2026, 11, 30, 19), payee: 'Cafe');
      await add(70, DateTime.utc(2026, 11, 10), payee: 'Cafe');
      await add(30, DateTime.utc(2026, 11, 11), payee: 'Shop');
      await add(900, DateTime.utc(2026, 11, 12), direction: 'credit');
      // 2026-10-31 19:00 UTC is 2026-11-01 00:30 IST: November.
      await add(5, DateTime.utc(2026, 10, 31, 19), payee: 'Cafe');
      final nov = await engine.budgetUsage(2026, 11);
      expect(nov.map((u) => u.category), [null, 'food', 'travel']);
      expect(nov[0].spent, const Paise(10500));
      expect(nov[1].spent, const Paise(7500));
      expect(nov[1].remaining, const Paise(2500));
      expect(nov[1].isOver, isFalse);
      expect(nov[2].spent, const Paise(0));
      final dec = await engine.budgetUsage(2026, 12);
      expect(dec[1].spent, const Paise(12000));
      expect(dec[1].isOver, isTrue);
      expect(dec[1].remaining, const Paise(-2000));
    });

    test('no budgets gives no usage', () async {
      expect(await engine.budgetUsage(2026, 11), isEmpty);
    });
  });

  group('recurring', () {
    test('needs three distinct months within 10% of the median', () async {
      await add(199, DateTime.utc(2026, 8, 5, 4), payee: 'Netflix');
      await add(199, DateTime.utc(2026, 9, 5, 4), payee: 'netflix');
      await add(205, DateTime.utc(2026, 10, 5, 4), payee: 'Netflix');
      await add(2000, DateTime.utc(2026, 10, 9, 4), payee: 'Netflix');
      // Two months only.
      await add(100, DateTime.utc(2026, 9, 1), payee: 'Gym');
      await add(100, DateTime.utc(2026, 10, 1), payee: 'Gym');
      await add(100, DateTime.utc(2026, 10, 2), payee: 'Gym');
      // Three months but only one near the median.
      await add(100, DateTime.utc(2026, 8, 3), upi: 'rent@hdfc');
      await add(100, DateTime.utc(2026, 9, 3), upi: 'rent@hdfc');
      await add(500, DateTime.utc(2026, 10, 3), upi: 'rent@hdfc');
      await add(900, DateTime.utc(2026, 11, 3), upi: 'rent@hdfc');
      await add(900, DateTime.utc(2026, 12, 3), upi: 'rent@hdfc');
      // Credits and payee-less rows are ignored.
      await add(50, DateTime.utc(2026, 8, 1), direction: 'credit', payee: 'P');
      await add(50, DateTime.utc(2026, 9, 1), direction: 'credit', payee: 'P');
      await add(50, DateTime.utc(2026, 10, 1), direction: 'credit', payee: 'P');
      await add(50, DateTime.utc(2026, 8, 1));
      final found = await engine.recurring(nowUtc: DateTime.utc(2026, 10, 20));
      expect(found, hasLength(1));
      final n = found.single;
      expect(n.payee, 'Netflix');
      expect(n.upiId, isNull);
      expect(n.months, 3);
      expect(n.amount, const Paise(20200));
      expect(n.lastSeen, DateTime.utc(2026, 10, 5, 4));
      expect(n.nextExpected, DateTime.utc(2026, 11, 5, 4));
    });

    test('median of an even count, UPI id fallback, month-end clamp', () async {
      // 2026-01-30 .. IST days; next month of Jan 30 is Feb 28.
      await add(100, DateTime.utc(2025, 11, 30, 4), upi: 'a@b');
      await add(110, DateTime.utc(2025, 12, 30, 4), upi: 'a@b');
      await add(105, DateTime.utc(2026, 1, 30, 4), upi: 'A@b');
      await add(105, DateTime.utc(2026, 1, 31, 4), upi: 'a@b');
      final found = await engine.recurring(nowUtc: DateTime.utc(2026, 2, 10));
      expect(found.single.payee, 'a@b');
      expect(found.single.upiId, 'a@b');
      expect(found.single.amount, const Paise(10500));
      expect(found.single.nextExpected, DateTime.utc(2026, 2, 28, 4));
    });

    test('year rollover and ordering by next date', () async {
      for (final m in [10, 11, 12]) {
        await add(100, DateTime.utc(2026, m, 20, 4), payee: 'Late');
      }
      for (final m in [9, 10, 11]) {
        await add(100, DateTime.utc(2026, m, 2, 4), payee: 'Early');
      }
      final found = await engine.recurring(nowUtc: DateTime.utc(2026, 12, 6));
      expect(found.map((r) => r.payee), ['Early', 'Late']);
      expect(found.last.nextExpected, DateTime.utc(2027, 1, 20, 4));
    });
  });

  group('recurring comes about once a month', () {
    final now = DateTime.utc(2026, 12, 1);

    test('a daily chai is not a monthly payment', () async {
      for (var day = 1; day <= 90; day++) {
        await add(20, DateTime.utc(2026, 9, day, 4), payee: 'Chai');
      }
      expect(await engine.recurring(nowUtc: now), isEmpty);
    });

    test('a weekly or fortnightly payment is not a monthly one', () async {
      for (var week = 0; week < 13; week++) {
        await add(100, DateTime.utc(2026, 9, 1 + 7 * week, 4), payee: 'Maid');
      }
      for (var half = 0; half < 7; half++) {
        await add(500, DateTime.utc(2026, 9, 1 + 14 * half, 4), payee: 'Cook');
      }
      expect(await engine.recurring(nowUtc: now), isEmpty);
    });

    test('one extra payment keeps the subscription', () async {
      for (final m in [9, 10, 11]) {
        await add(199, DateTime.utc(2026, m, 5, 4), payee: 'Netflix');
      }
      await add(199, DateTime.utc(2026, 10, 20, 4), payee: 'Netflix');
      expect((await engine.recurring(nowUtc: now)).single.months, 3);
    });

    test('two SIPs of one amount on the same day stay', () async {
      for (final m in [9, 10, 11]) {
        await add(5000, DateTime.utc(2026, m, 5, 4), payee: 'Groww');
        await add(5000, DateTime.utc(2026, m, 5, 5), payee: 'Groww');
      }
      expect(await engine.recurring(nowUtc: now), hasLength(1));
    });

    test('a 28-day recharge stays', () async {
      for (var cycle = 0; cycle < 13; cycle++) {
        await add(299, DateTime.utc(2026, 1, 1 + 28 * cycle, 4), payee: 'Jio');
      }
      expect(await engine.recurring(nowUtc: now), hasLength(1));
    });
  });

  group('recurring, active and keyed like the list', () {
    Future<void> monthly(String payee, List<int> months) async {
      for (final m in months) {
        await add(100, DateTime.utc(2026, m, 5, 4), payee: payee);
      }
    }

    test('drops a payee not seen within the active window', () async {
      await monthly('Old Gym', [5, 6, 7]);
      await monthly('Netflix', [9, 10, 11]);
      final now = DateTime.utc(2026, 12, 1);
      expect((await engine.recurring(nowUtc: now)).map((r) => r.payee), [
        'Netflix',
      ]);
      // The last payment 35 days ago is still active, 36 is not.
      final edge = DateTime.utc(2026, 11, 5, 4).add(const Duration(days: 35));
      expect(await engine.recurring(nowUtc: edge), hasLength(1));
      expect(
        await engine.recurring(nowUtc: edge.add(const Duration(days: 1))),
        isEmpty,
      );
    });

    test('keys the payee like the list and the top spends', () async {
      // Two spellings of one merchant are one recurring payee.
      await add(100, DateTime.utc(2026, 9, 5, 4), payee: 'Swiggy');
      await add(
        100,
        DateTime.utc(2026, 10, 5, 4),
        payee: 'SWIGGY LIMITED',
        upi: 'swiggy@icici',
      );
      await add(100, DateTime.utc(2026, 11, 5, 4), payee: 'Swiggy');
      final found = await engine.recurring(nowUtc: DateTime.utc(2026, 12, 1));
      final swiggy = found.single;
      expect(swiggy.merchantId, isNotNull);
      expect(swiggy.merchantName, isNotNull);
      expect(swiggy.merchantColor, isNotNull);
      expect(swiggy.key, spendGroupKey(merchantId: swiggy.merchantId));
      final top = await engine.topSpends(
        DateTime.utc(2026, 9),
        DateTime.utc(2026, 12),
      );
      expect(top.single.key, swiggy.key);
      expect(top.single.count, 3);
    });

    test('a scan-named payee keys by the scan name, like the list', () async {
      for (final m in [9, 10, 11]) {
        final id = await add(
          100,
          DateTime.utc(2026, m, 5, 4),
          upi: 'demo.shop@okbank',
        );
        await engine.database
            .into(engine.database.scanIntents)
            .insert(
              ScanIntentsCompanion.insert(
                pa: 'demo.shop@okbank',
                pn: const Value('Demo Store'),
                scannedAt: DateTime.utc(2026, m, 5, 4),
                matchedTxnId: Value(id),
              ),
            );
      }
      final found = await engine.recurring(nowUtc: DateTime.utc(2026, 12, 1));
      expect(found.single.key, 'p:demo store');
      expect(found.single.name, 'Demo Store');
      expect(found.single.payee, 'demo.shop@okbank');
    });

    test(
      'a payment with no name or UPI id of its own takes the scan\'s',
      () async {
        final ids = [
          for (final m in [9, 10, 11])
            await add(100, DateTime.utc(2026, m, 5, 4)),
        ];
        // Classified first: a rescan drops a scan match with no UPI id.
        await engine.reclassify();
        for (final (i, id) in ids.indexed) {
          await engine.database
              .into(engine.database.scanIntents)
              .insert(
                ScanIntentsCompanion.insert(
                  pa: 'demo.shop@okbank',
                  pn: const Value('Demo Store'),
                  scannedAt: DateTime.utc(2026, 9 + i, 5, 4),
                  matchedTxnId: Value(id),
                ),
              );
        }
        final found = await engine.recurring(nowUtc: DateTime.utc(2026, 12, 1));
        expect(found.single.key, 'p:demo store');
        expect(found.single.payee, 'Demo Store');
        expect(found.single.upiId, 'demo.shop@okbank');
        expect(found.single.txnIds, ids);
        final top = await engine.topSpends(
          DateTime.utc(2026, 9),
          DateTime.utc(2026, 12),
        );
        expect(top.single.key, found.single.key);
      },
    );

    test('a payment no scan names either stays out', () async {
      for (final m in [9, 10, 11]) {
        await add(100, DateTime.utc(2026, m, 5, 4));
      }
      expect(
        await engine.recurring(nowUtc: DateTime.utc(2026, 12, 1)),
        isEmpty,
      );
    });

    test('a plain payee keys as p:name', () async {
      await monthly('Ravi Kumar', [9, 10, 11]);
      final found = await engine.recurring(nowUtc: DateTime.utc(2026, 12, 1));
      expect(found.single.key, 'p:ravi kumar');
      expect(found.single.merchantId, isNull);
      expect(found.single.merchantName, isNull);
      expect(found.single.name, 'Ravi Kumar');
    });
  });

  group('one category rule', () {
    test('summary, entries and budgets agree on a payee rule', () async {
      await engine.upsertRule('cafe', 'food');
      await engine.setBudget(category: 'food', monthlyPaise: 100000);
      await add(120, DateTime.utc(2026, 12, 3, 4), payee: 'Cafe');
      await add(80, DateTime.utc(2026, 12, 4, 4), payee: 'Shop');
      final from = DateTime.utc(2026, 12);
      final to = DateTime.utc(2027, 1);
      final summary = await engine.periodSummary(from, to);
      final entries = await engine.watchLedger().first;
      final usage = await engine.budgetUsage(2026, 12);
      final top = await engine.topSpends(from, to);
      expect(summary.byCategory['food'], const Paise(12000));
      expect(
        entries.singleWhere((e) => e.counterparty == 'Cafe').category,
        'food',
      );
      expect(usage.single.spent, const Paise(12000));
      expect(top.firstWhere((t) => t.payee == 'Cafe').category, 'food');
      expect(summary.byCategory['other'], const Paise(8000));
      expect(
        (await engine.periodSummary(
          from,
          to,
          filters: const InsightFilters(categories: {'food'}),
        )).spend,
        const Paise(12000),
      );
    });
  });

  // One classify runs, the entry's transaction waits for the database, and a
  // second classify is queued. The transaction must not wait for that second
  // one, which waits for the database: every later query would hang.
  for (final (name, add) in [
    (
      'expense',
      () => engine.addManualExpense(
        amount: const Paise(100),
        occurredAt: DateTime.utc(2026, 1, 5),
        label: 'Tea',
      ),
    ),
    (
      'income',
      () => engine.addManualIncome(
        amount: const Paise(200),
        occurredAt: DateTime.utc(2026, 1, 5),
        label: 'Ravi',
      ),
    ),
  ]) {
    test(
      'an $name is saved once even when the classify after it fails',
      () async {
        // A thrown error would tell the user it was not saved, and a second try
        // would add it twice.
        await engine.database.customStatement(
          'CREATE TRIGGER broken BEFORE INSERT ON txn_classification '
          "BEGIN SELECT RAISE(ABORT, 'broken'); END",
        );
        final id = await add();
        await engine.database.customStatement('DROP TRIGGER broken');
        await engine.classifyIfDirty();
        expect((await engine.watchLedger().first).single.id, id);
        expect(await engine.database.hasUnclassified(), isFalse);
      },
    );

    test(
      'an $name added while the ledger is being classified is saved',
      () async {
        await Future.wait([
          engine.reclassify(),
          add(),
          engine.reclassify(),
        ]).timeout(const Duration(seconds: 5));
        expect(await engine.watchLedger().first, hasLength(1));
      },
    );
  }

  test(
    'setNote keeps, replaces and removes a note on a bank payment',
    () async {
      final at = DateTime.utc(2026, 12, 5, 6);
      final sms = smsOf('Rs 90.00 debited from A/c XX1234 to RAMU KAKA.', at);
      await engine.ingest([sms]);
      Future<LedgerEntry> paid() async => (await engine.watchLedger().first)
          .singleWhere((e) => e.counterparty == 'RAMU KAKA');
      final id = (await paid()).id;
      final woke = expectLater(
        engine.watchLedger().map((l) => l.single.note),
        emitsThrough('for tea'),
      );
      await engine.setNote(id, ' for tea ');
      await woke;
      // Reading the messages again leaves the user's words.
      await engine.ingest([sms]);
      expect((await paid()).note, 'for tea');
      await engine.setNote(id, 'for milk');
      expect((await paid()).note, 'for milk');
      await engine.setNote(id, '  ');
      expect((await paid()).note, isNull);
      await expectLater(engine.setNote(999, 'x'), throwsArgumentError);

      // The cash part of a split is not a payment of its own.
      await engine.setSplitShare(
        id,
        splitId: 's1',
        myShare: const Paise(10000),
        splitAmount: const Paise(20000),
      );
      final all = await engine.watchLedger().first;
      for (final part in all.where((e) => e.cashPartOf == id)) {
        await expectLater(engine.setNote(part.id, 'x'), throwsArgumentError);
      }
    },
  );

  group('editManualEntry', () {
    final at = DateTime.utc(2026, 12, 5, 6);
    Future<int> add({String? note}) => engine.addManualExpense(
      amount: const Paise(60000),
      occurredAt: at,
      label: 'Food & dining',
      category: 'food',
      note: note,
    );
    Future<LedgerEntry> entry(int id) async =>
        (await engine.watchLedger().first).singleWhere((e) => e.id == id);

    test('changes the name and note, and wakes the ledger', () async {
      final id = await add(note: 'old');
      final seen = engine.watchLedger().map((l) => l.single.note);
      final woke = expectLater(seen, emitsThrough('with Ravi'));
      await engine.editManualEntry(id, label: ' Lunch ', note: ' with Ravi ');
      await woke;
      final edited = await entry(id);
      expect(edited.counterparty, 'Lunch');
      expect(edited.note, 'with Ravi');
      expect(edited.category, 'food');
      expect(edited.amount, const Paise(60000));
      await engine.editManualEntry(id, label: 'Lunch', note: '  ');
      expect((await entry(id)).note, isNull);
    });

    test('teaches no category from the new name', () async {
      final id = await add();
      await engine.editManualEntry(id, label: 'Ramu Kaka');
      await engine.ingest([
        smsOf('Rs 90.00 debited from A/c XX1234 to RAMU KAKA.', at),
      ]);
      final paid = (await engine.watchLedger().first).singleWhere(
        (e) => e.id != id,
      );
      expect(paid.counterparty, 'RAMU KAKA');
      expect(paid.category, isNot('food'));
    });

    test('keeps a split, renaming its cash part with it', () async {
      final id = await add();
      await engine.setSplitShare(
        id,
        splitId: 's1',
        myShare: const Paise(70000),
        splitAmount: const Paise(90000),
      );
      await engine.editManualEntry(id, label: 'Team dinner');
      final all = await engine.watchLedger().first;
      expect(all.singleWhere((e) => e.id == id).splitId, 's1');
      final part = all.singleWhere((e) => e.cashPartOf == id);
      expect(part.counterparty, 'Team dinner');
      // The cash part is named by its payment, never by itself.
      await expectLater(
        engine.editManualEntry(part.id, label: 'Cash'),
        throwsArgumentError,
      );
      // Deleted by the user, it does not come back with a rename.
      await engine.deleteManualEntry(part.id);
      await engine.editManualEntry(id, label: 'Dinner');
      expect(await engine.watchLedger().first, hasLength(1));
    });

    test('refuses a message-made row, an unknown id and no name', () async {
      await engine.ingest([
        smsOf('Rs 90.00 debited from A/c XX1234 to RAMU KAKA.', at),
      ]);
      final paid = (await engine.watchLedger().first).single.id;
      final mine = await add();
      for (final (id, label) in [(paid, 'X'), (999, 'X'), (mine, '  ')]) {
        await expectLater(
          engine.editManualEntry(id, label: label, note: 'n'),
          throwsArgumentError,
        );
      }
      expect((await entry(paid)).counterparty, 'RAMU KAKA');
      expect((await entry(paid)).note, isNull);
    });
  });

  group('addManualExpense', () {
    test(
      'lands in the ledger as a spend, in integer paise, IST month',
      () async {
        // 19:00 UTC on 31 Dec is 00:30 IST on 1 Jan.
        final at = DateTime.utc(2026, 12, 31, 19);
        final id = await engine.addManualExpense(
          amount: const Paise(48650),
          occurredAt: at,
          label: 'Food & dining',
          category: 'food',
        );
        final entry = (await engine.watchLedger().first).single;
        expect(entry.id, id);
        expect(entry.amount, const Paise(48650));
        expect(entry.ledgerClass, LedgerClass.spend);
        expect(entry.direction, Direction.debit);
        expect(entry.bank, manualBank);
        expect(entry.method, PaymentMethod.other);
        expect(entry.counterparty, 'Food & dining');
        expect(entry.category, 'food');
        expect(entry.occurredAt, at);
        expect((await engine.monthSummary(2026, 12)).spend, const Paise(0));
        expect((await engine.monthSummary(2027, 1)).spend, const Paise(48650));
      },
    );

    test('a note is kept, trimmed, on spends and money received', () async {
      final at = DateTime.utc(2026, 1, 5);
      final spend = await engine.addManualExpense(
        amount: const Paise(100),
        occurredAt: at,
        label: 'Chai wala',
        note: '  two cups\nwith Ravi ',
      );
      await engine.addManualIncome(
        amount: const Paise(200),
        occurredAt: at.add(const Duration(days: 1)),
        label: 'Ravi',
        note: 'paid back',
      );
      await engine.addManualExpense(
        amount: const Paise(300),
        occurredAt: at.add(const Duration(days: 2)),
        label: 'Other',
        note: '   ',
      );
      final rows = await engine.watchLedger().first;
      expect(
        {for (final r in rows) r.counterparty: r.note},
        {
          'Chai wala': 'two cups\nwith Ravi',
          'Ravi': 'paid back',
          'Other': null,
        },
      );
      await engine.deleteManualEntry(spend);
      expect(
        await engine.database
            .customSelect(
              "SELECT 1 FROM user_decisions WHERE txn_id = $spend "
              "AND kind = 'note'",
            )
            .get(),
        isEmpty,
      );
    });

    test('a named entry teaches no other payment its category', () async {
      await engine.addManualExpense(
        amount: const Paise(100),
        occurredAt: DateTime.utc(2026, 12, 1),
        label: 'Zorbix',
        category: 'travel',
      );
      await engine.ingest([
        smsOf(
          'Rs 199.00 debited from A/c XX1234 to ZORBIX. UPI Reference '
          'number 634511111111',
          DateTime.utc(2026, 12, 3),
        ),
      ]);
      // The second run is the full one, which learns from the whole ledger.
      for (var run = 0; run < 2; run++) {
        final paid = (await engine.watchLedger().first).singleWhere(
          (e) => !e.isManual,
        );
        expect(paid.category, 'other', reason: 'run $run');
        await engine.reclassify();
      }
    });

    test('the default category stores no rule', () async {
      await engine.addManualExpense(
        amount: const Paise(100),
        occurredAt: DateTime.utc(2026, 1, 5),
        label: 'Other',
      );
      expect(await engine.rules(), isEmpty);
      expect((await engine.watchLedger().first).single.category, 'other');
    });

    test('the picked category wins over a rule for the label', () async {
      await engine.upsertRule('Food & dining', 'groceries');
      await engine.addManualExpense(
        amount: const Paise(100),
        occurredAt: DateTime.utc(2026, 1, 5),
        label: 'Food & dining',
        category: 'food',
      );
      expect((await engine.watchLedger().first).single.category, 'food');
    });

    Future<int> add(String category) => engine.addManualExpense(
      amount: const Paise(100),
      occurredAt: DateTime.utc(2026, 1, 5),
      label: 'Food & dining',
      category: category,
    );

    Future<Map<int, String>> categories() async => {
      for (final e in await engine.watchLedger().first) e.id: e.category,
    };

    test('entries with one label keep their own categories', () async {
      final first = await add('food');
      final second = await add('food');
      await engine.setCategory(first, 'groceries');
      expect(await categories(), {first: 'groceries', second: 'food'});
      expect(await engine.rules(), isEmpty);
    });

    test('an entry picked as Other is not asked about', () async {
      await add('other');
      expect(await engine.watchCategoryQuestions().first, isEmpty);
    });

    test('the category of entries an older version added is kept', () async {
      final food = await add('food');
      final other = await add('other');
      final db = engine.database;
      // As the older version stored them: a rule on the label, no decision.
      await db.customStatement('DELETE FROM user_decisions');
      await db.customStatement('DELETE FROM cursors');
      await db.customStatement(
        "UPDATE transactions SET counterparty = 'Other' WHERE id = $other",
      );
      await db.customStatement(
        'INSERT INTO category_rules (pattern, category, source) '
        "VALUES ('food & dining', 'food', 'manual')",
      );
      await engine.reclassify();
      await engine.keepManualCategories();

      expect(await engine.rules(), isEmpty);
      await engine.reclassify();
      expect(await categories(), {food: 'food', other: 'other'});
      expect(await engine.watchCategoryQuestions().first, isEmpty);
      // Only once: a decision the user takes back later stays gone.
      await engine.clearCategory(food);
      await engine.keepManualCategories();
      expect(
        await db.customSelect('SELECT txn_id FROM user_decisions').get(),
        hasLength(1),
      );
    });

    test('rejects a zero or negative amount', () {
      for (final value in [0, -5]) {
        expect(
          () => engine.addManualExpense(
            amount: Paise(value),
            occurredAt: DateTime.utc(2026, 1, 5),
            label: 'x',
          ),
          throwsArgumentError,
        );
      }
    });
  });

  group('addManualIncome', () {
    test('adds money received by hand', () async {
      final at = DateTime.utc(2026, 12, 5, 6);
      final id = await engine.addManualIncome(
        amount: const Paise(48000),
        occurredAt: at,
        label: 'Ravi',
      );
      final entry = (await engine.watchLedger().first).single;
      expect(entry.id, id);
      expect(entry.direction, Direction.credit);
      expect(entry.ledgerClass, LedgerClass.income);
      expect(entry.bank, manualBank);
      expect(entry.counterparty, 'Ravi');
      expect(entry.category, 'from_people');
      expect((await engine.monthSummary(2026, 12)).income, const Paise(48000));
    });

    test('money received rejects a spend category', () {
      expect(
        () => engine.addManualIncome(
          amount: const Paise(100),
          occurredAt: DateTime.utc(2026, 1, 5),
          label: 'x',
          category: 'food',
        ),
        throwsArgumentError,
      );
    });

    test('money received rejects a zero amount', () {
      expect(
        () => engine.addManualIncome(
          amount: const Paise(0),
          occurredAt: DateTime.utc(2026, 1, 5),
          label: 'x',
        ),
        throwsArgumentError,
      );
    });

    test('keeps the bank and account given', () async {
      await engine.addManualIncome(
        amount: const Paise(100),
        occurredAt: DateTime.utc(2026, 1, 5),
        label: 'x',
        bank: 'Canara',
        accountLast4: '1234',
      );
      final entry = (await engine.watchLedger().first).single;
      expect(entry.bank, 'Canara');
      expect(entry.accountLast4, '1234');
    });

    test('an entry with a bank and account is still a typed-in one', () async {
      await engine.addManualIncome(
        amount: const Paise(100),
        occurredAt: DateTime.utc(2026, 1, 5),
        label: 'x',
        bank: 'Canara',
        accountLast4: '1234',
      );
      final entry = (await engine.watchLedger().first).single;
      expect(entry.isManual, isTrue);
      expect(entry.channels, isEmpty);
      expect(entry.payeeLabel.kind, PayeeLabelKind.payee);
    });

    test('a row an SMS made is not typed-in', () async {
      await engine.ingest([
        smsFromFixture(
          loadFixtures().firstWhere((f) => f['name'] == 'hdfc_upi_sent'),
        ),
      ]);
      final entry = (await engine.watchLedger().first).single;
      expect(entry.isManual, isFalse);
      expect(entry.channels, {Channel.sms});
    });
  });

  test('wipe deletes the ledger, budgets and rules', () async {
    await add(100, DateTime.utc(2026, 1, 5, 4), payee: 'Shop');
    await engine.setBudget(monthlyPaise: 5000);
    await engine.upsertRule('shop', 'food');
    await engine.wipe();
    expect(await engine.watchLedger().first, isEmpty);
    expect(await engine.budgets(), isEmpty);
    expect(await engine.rules(), isEmpty);
  });

  group('deleteManualEntry (#202)', () {
    final at = DateTime.utc(2026, 12, 5, 6);

    test('deletes a hand-added entry and everything about it', () async {
      final spend = await engine.addManualExpense(
        amount: const Paise(100000),
        occurredAt: at,
        label: 'Ravi',
        category: 'food',
      );
      final income = await engine.addManualIncome(
        amount: const Paise(100000),
        occurredAt: at.add(const Duration(hours: 1)),
        label: 'Ravi',
      );
      await engine.setCategory(spend, 'groceries');
      expect((await engine.watchLinkSuggestions().first), hasLength(1));

      expect(await engine.deleteManualEntry(spend), DeleteEntryResult.deleted);

      final left = await engine.watchLedger().first;
      expect(left.map((e) => e.id), [income]);
      expect((await engine.monthSummary(2026, 12)).spend, const Paise(0));
      expect(await engine.watchLinkSuggestions().first, isEmpty);
      final db = engine.database;
      expect(await db.select(db.txnGroups).get(), isEmpty);
      expect(await db.select(db.txnGroupMembers).get(), isEmpty);
      expect(
        await (db.select(
          db.paymentPrompts,
        )..where((p) => p.txnId.equals(spend))).get(),
        isEmpty,
      );
      expect(
        await (db.select(
          db.userDecisions,
        )..where((d) => d.txnId.equals(spend))).get(),
        isEmpty,
      );
      expect(
        await (db.select(
          db.txnClassification,
        )..where((c) => c.txnId.equals(spend))).get(),
        isEmpty,
      );
    });

    Future<List<int>> manualChain() async {
      final t = DateTime.utc(2026, 12, 5, 6);
      return [
        await engine.addManualIncome(
          amount: const Paise(200000),
          occurredAt: t,
          label: 'Asha',
        ),
        await engine.addManualExpense(
          amount: const Paise(60000),
          occurredAt: t.add(const Duration(hours: 1)),
          label: 'Asha',
        ),
        await engine.addManualIncome(
          amount: const Paise(60000),
          occurredAt: t.add(const Duration(hours: 2)),
          label: 'Asha',
        ),
      ];
    }

    test('a clubbed group of three keeps the other two', () async {
      final ids = await manualChain();
      final group = (await engine.watchLinkSuggestions().first).single;
      expect(group.members, hasLength(3));
      await engine.clubGroup(group.id);
      expect(await engine.deleteManualEntry(ids[2]), DeleteEntryResult.deleted);
      final db = engine.database;
      final groups = await db.select(db.txnGroups).get();
      expect(groups.single.status, 'clubbed');
      expect(groups.single.memberKey, '${ids[0]},${ids[1]}');
      final members = await db.select(db.txnGroupMembers).get();
      expect(members.map((m) => m.txnId).toSet(), {ids[0], ids[1]});
      final left = await engine.watchLedger().first;
      expect(
        left.where((e) => e.groupStatus == GroupStatus.clubbed),
        isNotEmpty,
      );
    });

    test(
      'a clubbed group shrinking onto a separate set still deletes',
      () async {
        final t = DateTime.utc(2026, 12, 5, 6);
        final a = await engine.addManualIncome(
          amount: const Paise(200000),
          occurredAt: t,
          label: 'Asha',
        );
        final b = await engine.addManualExpense(
          amount: const Paise(60000),
          occurredAt: t.add(const Duration(hours: 1)),
          label: 'Asha',
        );
        await engine.keepSeparate(
          (await engine.watchLinkSuggestions().first).single.id,
        );
        final c = await engine.addManualIncome(
          amount: const Paise(60000),
          occurredAt: t.add(const Duration(hours: 2)),
          label: 'Asha',
        );
        await engine.clubGroup(
          (await engine.watchLinkSuggestions().first).single.id,
        );

        expect(await engine.deleteManualEntry(c), DeleteEntryResult.deleted);

        final db = engine.database;
        final groups = await db.select(db.txnGroups).get();
        expect(groups.map((g) => g.memberKey), ['$a,$b']);
        expect(groups.single.status, 'clubbed');
        expect(await engine.watchLedger().first, hasLength(2));
      },
    );

    test('a suggested group is dropped and found again without it', () async {
      final ids = await manualChain();
      await engine.deleteManualEntry(ids[2]);
      final db = engine.database;
      final groups = await db.select(db.txnGroups).get();
      expect(groups.single.status, 'suggested');
      expect(groups.single.memberKey, '${ids[0]},${ids[1]}');
    });

    test('a group of two goes when one member is deleted', () async {
      final ids = await manualChain();
      final group = (await engine.watchLinkSuggestions().first).single;
      await engine.clubGroup(group.id, memberTxnIds: {ids[0], ids[1]});
      await engine.deleteManualEntry(ids[1]);
      final db = engine.database;
      expect(await db.select(db.txnGroups).get(), isEmpty);
      expect(await db.select(db.txnGroupMembers).get(), isEmpty);
      expect(await engine.watchLedger().first, hasLength(2));
    });

    test('never deletes a message-made row', () async {
      await engine.ingest([
        smsOf(
          'An amount of INR 100.00 has been DEBITED to your account XXX111 '
          'on 05/12/2026. Total Avail.bal INR 900.00. Dial 1930 to report '
          'cyber fraud- Canara Bank',
          at,
          sender: 'VM-CANBNK',
        ),
      ]);
      final db = engine.database;
      final id = (await engine.watchLedger().first).single.id;
      expect(await engine.deleteManualEntry(id), DeleteEntryResult.notManual);
      expect(await engine.deleteManualEntry(9999), DeleteEntryResult.notManual);
      expect(await db.select(db.transactions).get(), hasLength(1));
    });

    test('an entry with a split is kept', () async {
      final id = await engine.addManualExpense(
        amount: const Paise(100000),
        occurredAt: at,
        label: 'Dinner',
      );
      await engine.setSplitShare(id, splitId: 's1', myShare: Paise(20000));
      expect(await engine.deleteManualEntry(id), DeleteEntryResult.hasSplit);
      expect(await engine.watchLedger().first, hasLength(1));
      await engine.clearSplitShare(id);
      await engine.setSettlementLink(
        id,
        settlementId: 'st1',
        settled: const Paise(100),
      );
      expect(await engine.deleteManualEntry(id), DeleteEntryResult.hasSplit);
      expect(await engine.watchLedger().first, hasLength(1));
    });
  });
}
