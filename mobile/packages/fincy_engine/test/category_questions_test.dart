import 'package:drift/drift.dart' show Value;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/pipeline/classify_all.dart'
    show decisionLooksRight;
import 'package:fincy_engine/src/classify/category_questions.dart';
import 'package:fincy_engine/src/classify/merchants.dart' show categoryKeys;
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late FincyEngine engine;
  late FincyDatabase db;

  setUp(() async {
    engine = await openTestEngine();
    db = engine.database;
  });
  tearDown(() => engine.close());

  // The fixtures are dated 2026-12-05: every watch reads this clock, never
  // the wall clock, so the 7 and 90 day windows hold on any run date.
  final fixedNow = DateTime.utc(2026, 12, 10, 6);

  Future<int> addSpend(String payee) => db
      .into(db.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: 30000,
          direction: Direction.debit.name,
          ledgerClass: LedgerClass.spend.name,
          occurredAt: DateTime.utc(2026, 12, 5, 6),
          bank: 'HDFC',
          counterparty: Value(payee),
          method: PaymentMethod.upi.name,
        ),
      );

  Future<LedgerEntry> entry(int id) async =>
      (await engine.watchLedger().first).firstWhere((e) => e.id == id);

  test('snoozeQuestion stores and overwrites the time', () async {
    final old = DateTime.utc(2020);
    await db
        .into(db.questionSnoozes)
        .insert(QuestionSnoozesCompanion.insert(key: 'a@upi', snoozedAt: old));
    await engine.snoozeQuestion('a@upi');
    await engine.snoozeQuestion('txn:7');
    final rows = await db.select(db.questionSnoozes).get();
    expect(rows.map((r) => r.key).toSet(), {'a@upi', 'txn:7'});
    final a = rows.firstWhere((r) => r.key == 'a@upi');
    expect(a.snoozedAt.isAfter(old), isTrue);
  });

  test('clearCategory removes only that payment category and '
      'reclassifies to source none', () async {
    final a = await addSpend('Kiran Store');
    final b = await addSpend('Other Shop');
    await engine.setCategory(a, 'groceries');
    await engine.setCategory(b, 'shopping');
    await engine.confirmLooksRight(a);
    expect((await entry(a)).categorySource, CategorySource.userTxn);

    await engine.clearCategory(a);

    expect((await entry(a)).categorySource, CategorySource.none);
    expect((await entry(b)).category, 'shopping');
    final kinds = (await db.select(db.userDecisions).get())
        .where((d) => d.txnId == a)
        .map((d) => d.kind);
    expect(kinds, [decisionLooksRight]);
  });

  test('wipe clears question_snoozes', () async {
    await engine.snoozeQuestion('a@upi');
    await engine.wipe();
    expect(await db.select(db.questionSnoozes).get(), isEmpty);
  });

  group('buildCategoryQuestions', () {
    final now = DateTime.utc(2026, 12, 10, 6);
    DateTime daysAgo(int d, [int hour = 6]) =>
        DateTime.utc(2026, 12, 10 - d, hour);

    LedgerEntry e(
      int id, {
      String? payee,
      String? upi,
      int paise = 10000,
      DateTime? at,
      LedgerClass cls = LedgerClass.spend,
      CategorySource source = CategorySource.none,
      String category = 'other',
      bool excluded = false,
      GroupStatus? groupStatus,
      GroupRole? groupRole,
    }) => LedgerEntry(
      id: id,
      amount: Paise(paise),
      direction: Direction.debit,
      ledgerClass: cls,
      occurredAt: at ?? daysAgo(1),
      bank: 'HDFC',
      method: PaymentMethod.upi,
      counterparty: payee,
      upiId: upi,
      category: category,
      categorySource: source,
      excluded: excluded,
      groupStatus: groupStatus,
      groupRole: groupRole,
    );

    List<CategoryQuestion> build(
      List<LedgerEntry> entries, {
      Map<String, DateTime> snoozes = const {},
      Set<String>? keys,
      Map<int, String>? payeeKeys,
      ({DateTime fromUtc, DateTime toUtc})? period,
    }) => buildCategoryQuestions(
      words: loadShopWords(),
      entries: entries,
      payeeKeys:
          payeeKeys ??
          {
            for (final e in entries)
              e.id: ?payeeKeyOf(upiId: e.upiId, counterparty: e.counterparty),
          },
      snoozes: snoozes,
      categoryKeys: keys ?? categoryKeys,
      now: now,
      period: period,
    );

    // Sep 1 to Dec 1 2026 IST: 00:00 IST is 18:30 UTC the evening before.
    final sepToNov = (
      fromUtc: DateTime.utc(2026, 8, 31, 18, 30),
      toUtc: DateTime.utc(2026, 11, 30, 18, 30),
    );

    test('a period keeps from, drops to, and groups only what is inside', () {
      final entries = [
        e(1, payee: 'Before', at: DateTime.utc(2026, 8, 31, 18, 29)),
        e(2, payee: 'First', at: DateTime.utc(2026, 8, 31, 18, 30)),
        e(3, payee: 'Last', at: DateTime.utc(2026, 11, 30, 12)),
        e(4, payee: 'End', at: DateTime.utc(2026, 11, 30, 18, 30)),
      ];
      expect(
        build(entries, period: sepToNov).map((q) => q.key),
        unorderedEquals(['first', 'last']),
      );
    });

    test('a payee in and out of the period counts only what is inside', () {
      final qs = build([
        e(1, payee: 'Kiran', at: DateTime.utc(2026, 8, 20)),
        e(2, payee: 'Kiran', at: DateTime.utc(2026, 9, 5), paise: 20000),
        e(3, payee: 'Kiran', at: DateTime.utc(2026, 12, 2)),
      ], period: sepToNov);
      expect(qs, hasLength(1));
      expect(qs.single.txnIds, [2]);
      expect(qs.single.count, 1);
      expect(qs.single.totalPaise, 20000);
    });

    test('no period asks about every uncategorised payment', () {
      final entries = [
        e(1, payee: 'Old', at: DateTime.utc(2026, 1, 5)),
        e(2, payee: 'New', at: DateTime.utc(2026, 12, 2)),
      ];
      expect(build(entries).map((q) => q.key), unorderedEquals(['old', 'new']));
    });

    test('the learning still uses payments outside the period', () {
      final qs = build([
        e(
          1,
          payee: 'Kiran Cafe',
          at: DateTime.utc(2026, 1, 5),
          source: CategorySource.userRule,
          category: 'food',
        ),
        e(2, payee: 'Kiran Cafe', at: DateTime.utc(2026, 9, 5)),
      ], period: sepToNov);
      expect(qs.single.txnIds, [2]);
      expect(qs.single.guess, isNotNull);
    });

    test('only source-none spend rows become questions', () {
      final qs = build([
        e(1, payee: 'Asha Rao'),
        e(2, payee: 'Credit', cls: LedgerClass.income),
        e(3, payee: 'Self', cls: LedgerClass.transfer),
        e(4, payee: 'Card', cls: LedgerClass.grouped),
        e(5, payee: 'Review', cls: LedgerClass.needsReview),
        e(6, payee: 'Gone', excluded: true),
        e(
          7,
          payee: 'Club',
          groupStatus: GroupStatus.clubbed,
          groupRole: GroupRole.member,
        ),
        e(8, payee: 'Swiggy', source: CategorySource.merchant),
        e(9, payee: 'Rule', source: CategorySource.userRule),
        e(10, payee: 'Kw', source: CategorySource.keyword),
        e(11, payee: 'Pat', source: CategorySource.pattern),
        e(12, payee: 'Mine', source: CategorySource.userTxn),
        e(
          13,
          payee: 'Anchor',
          groupStatus: GroupStatus.clubbed,
          groupRole: GroupRole.anchor,
        ),
      ]);
      expect(qs.map((q) => q.key), unorderedEquals(['asha rao', 'anchor']));
    });

    test('a payment with no payee of its own has no rule key', () {
      final qs = build([
        e(1, upi: 'scan@upi', payee: 'Scan Shop'),
      ], payeeKeys: const {});
      expect(qs.single.key, 'txn:1');
      expect(qs.single.rulePattern, isNull);
      expect(qs.single.shown.upiId, 'scan@upi');
    });

    test('groups by payeeKeyOf with counts, totals and newest first', () {
      final qs = build([
        e(1, upi: 'Kiran@UPI', payee: 'Kiran A', paise: 100, at: daysAgo(3)),
        e(2, upi: 'kiran@upi', payee: 'Kiran B', paise: 200, at: daysAgo(1)),
        e(3, payee: ' Raju   Tea ', paise: 400, at: daysAgo(2)),
        e(4, paise: 800, at: daysAgo(4)),
      ]);
      expect(qs, hasLength(3));
      final k = qs.firstWhere((q) => q.key == 'kiran@upi');
      expect(k.txnIds, [2, 1]);
      expect(k.count, 2);
      expect(k.totalPaise, 300);
      expect(k.shown.id, 2);
      expect(k.rulePattern, 'kiran@upi');
      final r = qs.firstWhere((q) => q.key == 'raju tea');
      expect(r.rulePattern, 'raju tea');
      final none = qs.firstWhere((q) => q.key == 'txn:4');
      expect(none.rulePattern, isNull);
      expect(none.txnIds, [4]);
    });

    test('guess and why', () {
      final q = build([e(1, payee: 'Sharma Kirana')]).single;
      expect(q.guess, 'groceries');
      expect(q.guessReason, GuessReason.shopWord);
      expect(q.guessWord, 'Kirana');
      final p = build([e(2, payee: 'Asha Rao')]).single;
      expect(p.guess, 'personal_transfer');
      expect(p.guessReason, GuessReason.person);
      final n = build([e(3, payee: 'X1')]).single;
      expect(n.guess, isNull);
      expect(n.guessReason, GuessReason.none);
      expect(n.guessWord, isNull);
    });

    test('likely: guess, most used in 90 days, then fillers', () {
      final used = [
        for (var i = 0; i < 3; i++)
          e(
            100 + i,
            payee: 'a$i',
            source: CategorySource.userTxn,
            category: 'custom:abc',
            at: daysAgo(10),
          ),
        for (var i = 0; i < 2; i++)
          e(
            110 + i,
            payee: 'b$i',
            source: CategorySource.userRule,
            category: 'rent',
            at: daysAgo(20),
          ),
        // Older than 90 days, a credit, excluded, uncategorised: not counted.
        for (var i = 0; i < 5; i++)
          e(
            120 + i,
            payee: 'c$i',
            source: CategorySource.userRule,
            category: 'fuel',
            at: daysAgo(120),
          ),
        e(
          130,
          source: CategorySource.userRule,
          category: 'health',
          excluded: true,
        ),
        e(
          131,
          source: CategorySource.userRule,
          category: 'health',
          cls: LedgerClass.income,
        ),
      ];
      final q = build(
        [...used, e(1, payee: 'Sharma Kirana')],
        keys: {...categoryKeys, 'custom:abc'},
      ).single;
      expect(q.likely, ['groceries', 'custom:abc', 'rent', 'food']);
      final none = build(used, keys: {...categoryKeys, 'custom:abc'});
      expect(none, isEmpty);
      final q2 = build([e(1, payee: 'X1')]).single;
      expect(q2.likely, ['food', 'groceries', 'shopping', 'other']);
    });

    test('likely has no repeats and never a deleted custom category', () {
      final entries = [
        for (var i = 0; i < 3; i++)
          e(
            100 + i,
            payee: 'a$i',
            source: CategorySource.userTxn,
            category: 'custom:gone',
          ),
        e(110, payee: 'b', source: CategorySource.userTxn, category: 'food'),
        e(1, payee: 'Sharma Kirana'),
      ];
      final q = build(entries).single;
      expect(q.likely, ['groceries', 'food', 'shopping', 'other']);
      expect(q.likely.toSet(), hasLength(4));
      expect(q.likely.every(categoryKeys.contains), isTrue);
    });

    group('likely is per payment', () {
      LedgerEntry mine(
        int id,
        String payee,
        String category, {
        int paise = 10000,
        DateTime? at,
        CategorySource source = CategorySource.userTxn,
      }) => e(
        id,
        payee: payee,
        paise: paise,
        at: at ?? daysAgo(1),
        source: source,
        category: category,
      );

      test('two questions get different chips by amount band', () {
        final history = [
          for (var i = 0; i < 4; i++)
            mine(100 + i, 'p$i', 'rent', paise: 2000000, at: daysAgo(5)),
          for (var i = 0; i < 4; i++)
            mine(
              110 + i,
              'q$i',
              'food',
              paise: 5000,
              at: daysAgo(5),
              source: CategorySource.userRule,
            ),
        ];
        final qs = build([
          ...history,
          e(1, payee: 'Zebra', paise: 2000000),
          e(2, payee: 'Yak', paise: 5000),
        ]);
        final big = qs.firstWhere((q) => q.key == 'zebra');
        final small = qs.firstWhere((q) => q.key == 'yak');
        expect(big.likely.first, 'rent');
        expect(small.likely.first, 'food');
        expect(big.likely, isNot(small.likely));
      });

      test('time of day changes the chips', () {
        final history = [
          for (var i = 0; i < 3; i++)
            mine(100 + i, 'm$i', 'transport', at: daysAgo(4, 2)),
          for (var i = 0; i < 3; i++)
            mine(110 + i, 'n$i', 'entertainment', at: daysAgo(4, 14)),
        ];
        final qs = build([
          ...history,
          e(1, payee: 'Zebra', at: daysAgo(1, 2)),
          e(2, payee: 'Yak', at: daysAgo(1, 14)),
        ]);
        expect(
          qs.firstWhere((q) => q.key == 'zebra').likely.first,
          'transport',
        );
        expect(
          qs.firstWhere((q) => q.key == 'yak').likely.first,
          'entertainment',
        );
      });

      test('weekend choices count for a weekend payment', () {
        // Sat 5 Dec food, Mon 7 Dec groceries; the question is Sun 6 Dec.
        final history = [
          mine(100, 'Zebra', 'food', at: daysAgo(5)),
          mine(101, 'Zebra', 'groceries', at: daysAgo(3)),
        ];
        final sunday = build([
          ...history,
          e(1, payee: 'Zebra', at: daysAgo(4)),
        ]);
        expect(sunday.single.likely.take(2), ['food', 'groceries']);
        final tuesday = build([
          ...history,
          e(1, payee: 'Zebra', at: daysAgo(2)),
        ]);
        expect(tuesday.single.likely.take(2), ['groceries', 'food']);
      });

      test('a recent choice for a similar payee beats global popularity', () {
        final popular = [
          for (var i = 0; i < 8; i++)
            mine(100 + i, 'g$i', 'groceries', source: CategorySource.merchant),
        ];
        final q = build([
          ...popular,
          mine(1, 'Bharat', 'fuel', at: daysAgo(2)),
          e(2, payee: 'Bharat'),
        ]).single;
        expect(q.likely.first, 'fuel');
        expect(q.likely, contains('groceries'));
      });

      test('a choice made by an automatic class is not a user choice', () {
        final q = build([
          mine(1, 'Bharat', 'fuel', source: CategorySource.keyword),
          mine(3, 'Zebra', 'health'),
          e(2, payee: 'Bharat'),
        ]).single;
        // Own choice in the same band (health) outranks the automatic fuel.
        expect(q.likely.take(2), ['health', 'fuel']);
      });

      test('newer choices outweigh older ones', () {
        final q = build([
          mine(1, 'Zebra', 'health', at: daysAgo(100)),
          mine(2, 'Zebra', 'health', at: daysAgo(101)),
          mine(3, 'Zebra', 'fuel', at: daysAgo(2)),
          e(4, payee: 'Zebra'),
        ]).single;
        expect(q.likely.take(2), ['fuel', 'health']);
      });

      test('the guess stays first', () {
        final q = build([
          mine(1, 'Sharma', 'rent'),
          e(2, payee: 'Sharma Kirana'),
        ]).single;
        expect(q.likely.take(2), ['groceries', 'rent']);
      });

      test('a custom category the user uses ranks in', () {
        final q = build(
          [
            mine(1, 'Zebra', 'custom:abc'),
            mine(2, 'Zebra', 'custom:gone'),
            e(3, payee: 'Zebra'),
          ],
          keys: {...categoryKeys, 'custom:abc'},
        ).single;
        expect(q.likely.first, 'custom:abc');
        expect(q.likely, isNot(contains('custom:gone')));
      });

      test('an UPI handle word counts as a similar payee', () {
        final q = build([
          e(
            1,
            upi: 'bharatfuel99@ybl',
            source: CategorySource.userRule,
            category: 'fuel',
          ),
          e(2, upi: 'bharatfuel@okaxis', paise: 500000),
        ]).single;
        expect(q.likely.first, 'fuel');
      });

      bool rentBeforeFood(List<String> likely) =>
          likely.indexOf('rent') < likely.indexOf('food');

      List<LedgerEntry> rentHistory() => [
        for (var i = 0; i < 3; i++)
          e(
            200 + i,
            payee: 'Landlord $i',
            source: CategorySource.userTxn,
            category: 'rent',
            paise: 2000000,
          ),
      ];

      test('two different paytmqr merchants share no payee signal', () {
        final q = build([
          ...rentHistory(),
          e(
            1,
            payee: 'Chai Stall',
            upi: 'paytmqr1abc@paytm',
            source: CategorySource.userTxn,
            category: 'food',
          ),
          e(2, payee: 'Hardware Hub', upi: 'paytmqr9xyz@paytm', paise: 500000),
        ]).single;
        expect(rentBeforeFood(q.likely), isTrue);
      });

      test('generic words and common surnames are not payee signals', () {
        final q = build([
          ...rentHistory(),
          mine(1, 'Kumar General Store', 'food'),
          e(2, payee: 'Kumar Hardware Store', paise: 500000),
        ]).single;
        expect(rentBeforeFood(q.likely), isTrue);
      });

      test('a rare distinctive shared word still is a payee signal', () {
        final q = build([
          ...rentHistory(),
          mine(1, 'Zyxwv Cafe', 'food'),
          e(2, payee: 'Zyxwv Qwerty', paise: 500000),
        ]).single;
        expect(rentBeforeFood(q.likely), isFalse);
      });

      test('a word seen across many payees stops being a signal', () {
        final q = build([
          ...rentHistory(),
          mine(1, 'Zyxwv Cafe', 'food'),
          for (var i = 0; i < 6; i++) e(10 + i, payee: 'Zyxwv Shop$i'),
          e(2, payee: 'Zyxwv Qwerty', paise: 500000),
        ]);
        expect(
          rentBeforeFood(q.firstWhere((x) => x.shown.id == 2).likely),
          isTrue,
        );
      });

      test('a word filed under many categories stops being a signal', () {
        final q = build([
          ...rentHistory(),
          mine(1, 'Zyxwv Cafe', 'food'),
          mine(3, 'Zyxwv Gas', 'fuel'),
          mine(4, 'Zyxwv Gym', 'health'),
          mine(5, 'Zyxwv Tour', 'travel'),
          e(2, payee: 'Zyxwv Qwerty', paise: 500000),
        ]).single;
        expect(rentBeforeFood(q.likely), isTrue);
      });

      test('always four distinct valid chips, also with no history', () {
        final empty = build([e(1, payee: 'Zebra'), e(2, payee: 'Asha Rao')]);
        for (final q in empty) {
          expect(q.likely, hasLength(4));
          expect(q.likely.toSet(), hasLength(4));
          expect(q.likely.every(categoryKeys.contains), isTrue);
        }
        final one = build([mine(1, 'Zebra', 'fuel'), e(2, payee: 'Zebra')]);
        expect(one.single.likely, ['fuel', 'food', 'groceries', 'shopping']);
      });

      test('ties break on the category key, whatever the input order', () {
        final rows = [
          mine(1, 'Zebra', 'health'),
          mine(2, 'Zebra', 'fuel'),
          e(3, payee: 'Zebra'),
        ];
        final a = build(rows).single.likely;
        final b = build(rows.reversed.toList()).single.likely;
        expect(a.take(2), ['fuel', 'health']);
        expect(b, a);
      });

      test('a thin pattern bucket and a future-dated choice stay sane', () {
        final q = build([
          mine(1, 'p', 'fuel', paise: 1, at: daysAgo(-3)),
          e(2, payee: 'Zebra', paise: 1),
        ]).single;
        expect(q.likely.first, 'fuel');
        expect(q.likely.toSet(), hasLength(4));
      });
    });

    test(
      "cards are newest to oldest by the payee's latest unsorted payment",
      () {
        final qs = build([
          e(1, payee: 'Payee A', paise: 5000, at: daysAgo(2)),
          e(2, payee: 'Payee B', paise: 500000, at: daysAgo(20)),
          e(3, payee: 'Payee C', paise: 1000, at: daysAgo(1, 5)),
          e(4, payee: 'Payee B', paise: 100, at: daysAgo(21)),
          e(5, payee: 'Tie Low', paise: 1, at: daysAgo(10)),
          e(6, payee: 'Tie High', paise: 1, at: daysAgo(10)),
        ]);
        expect(qs.map((q) => q.key), [
          'payee c',
          'payee a',
          'tie high',
          'tie low',
          'payee b',
        ]);
      },
    );

    test('put-off cards stay last', () {
      final qs = build(
        [
          e(1, payee: 'Newest Put Off', at: daysAgo(1, 5)),
          e(2, payee: 'Thirty Days', at: daysAgo(30)),
          e(3, payee: 'Snooze Early', at: daysAgo(3)),
          e(4, payee: 'Snooze Late', at: daysAgo(2)),
        ],
        snoozes: {
          'newest put off': daysAgo(1, 6),
          'snooze late': daysAgo(0, 1),
          'snooze early': daysAgo(1, 1),
        },
      );
      expect(qs.map((q) => q.key), [
        'thirty days',
        'snooze early',
        'newest put off',
        'snooze late',
      ]);
    });

    test('a snooze older than the newest payment no longer counts', () {
      final qs = build(
        [
          e(1, payee: 'Back', at: daysAgo(1, 8)),
          e(2, payee: 'Back', at: daysAgo(4)),
          e(3, payee: 'Still', at: daysAgo(2)),
        ],
        snoozes: {'back': daysAgo(1), 'still': daysAgo(1)},
      );
      expect(qs.map((q) => q.key), ['back', 'still']);
      expect(qs.map((q) => q.snoozed), [false, true]);
    });
  });

  group('watchCategoryQuestions', () {
    Future<List<CategoryQuestion>> questions() =>
        engine.watchCategoryQuestions(now: () => fixedNow).first;

    test('a period limits the watch to the payments inside it', () async {
      await addSpend('Kiran Store');
      Future<List<CategoryQuestion>> within(DateTime from, DateTime to) =>
          engine
              .watchCategoryQuestions(
                now: () => fixedNow,
                period: (fromUtc: from, toUtc: to),
              )
              .first;
      // The payment is dated 2026-12-05.
      expect(
        await within(
          DateTime.utc(2026, 8, 31, 18, 30),
          DateTime.utc(2026, 11, 30, 18, 30),
        ),
        isEmpty,
      );
      expect(
        (await within(
          DateTime.utc(2026, 11, 30, 18, 30),
          DateTime.utc(2026, 12, 31, 18, 30),
        )).map((q) => q.key),
        ['kiran store'],
      );
    });

    test('a second span is asked about too, not what lies between', () async {
      Future<void> on(int month, String payee) => db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: 30000,
              direction: Direction.debit.name,
              ledgerClass: LedgerClass.spend.name,
              occurredAt: DateTime.utc(2026, month, 5, 6),
              bank: 'HDFC',
              counterparty: Value(payee),
              method: PaymentMethod.upi.name,
            ),
          );
      await on(9, 'Kiran Store');
      await on(10, 'Middle Shop');
      await on(10, 'Kiran Store');
      await on(11, 'Kiran Store');
      await on(11, 'Late Shop');
      ({DateTime fromUtc, DateTime toUtc}) month(int m) => (
        fromUtc: DateTime.utc(2026, m, 0, 18, 30),
        toUtc: DateTime.utc(2026, m + 1, 0, 18, 30),
      );
      final asked = await engine
          .watchCategoryQuestions(
            now: () => fixedNow,
            period: month(9),
            also: month(11),
          )
          .first;
      expect(
        {for (final q in asked) q.key: q.count},
        {'kiran store': 2, 'late shop': 1},
      );
    });

    test('today payments are not questions', () async {
      // 2026-12-10 10:00 IST is today at fixedNow (11:30 IST).
      final today = await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: 30000,
              direction: Direction.debit.name,
              ledgerClass: LedgerClass.spend.name,
              occurredAt: DateTime.utc(2026, 12, 10, 4, 30),
              bank: 'HDFC',
              counterparty: const Value('Today Shop'),
              method: PaymentMethod.upi.name,
            ),
          );
      await addSpend('Old Shop');
      expect((await questions()).map((q) => q.key), ['old shop']);

      // After IST midnight the same payment belongs to Just paid.
      final nextDay = await engine
          .watchCategoryQuestions(now: () => DateTime.utc(2026, 12, 10, 19))
          .first;
      expect(nextDay.map((q) => q.txnIds).expand((i) => i), contains(today));
    });

    test('answering removes, undoing restores', () async {
      final a = await addSpend('Kiran Store');
      final b = await addSpend('Kiran Store');
      var qs = await questions();
      expect(qs, hasLength(1));
      final q = qs.single;
      expect(q.rulePattern, 'kiran store');
      expect(q.count, 2);
      expect(q.guess, 'groceries');
      expect(q.snoozed, isFalse);

      await engine.setCategory(q.shown.id, 'food');
      qs = await questions();
      expect(qs.single.count, 1);
      expect(qs.single.shown.id, q.txnIds.last);

      await engine.clearCategory(q.shown.id);
      expect((await questions()).single.count, 2);

      await engine.upsertRule(q.rulePattern!, 'food');
      expect(await questions(), isEmpty);

      await engine.removeRule(q.rulePattern!);
      expect((await questions()).single.count, 2);
      expect({a, b}, q.txnIds.toSet());
    });

    test(
      'a scan UPI id is shown but the rule key is the row own payee',
      () async {
        final id = await addSpend('Scan Shop');
        await db
            .into(db.scanIntents)
            .insert(
              ScanIntentsCompanion.insert(
                pa: 'shop@upi',
                pn: const Value('Scan Shop'),
                amountPaise: const Value(30000),
                scannedAt: DateTime.utc(2026, 12, 5, 5, 50),
              ),
            );
        await engine.reclassify();
        final q = (await questions()).single;
        expect(q.shown.upiId, 'shop@upi');
        expect(q.key, 'scan shop');
        expect(q.rulePattern, 'scan shop');
        await engine.upsertRule(q.rulePattern!, 'food');
        expect(await questions(), isEmpty);
        expect(id, q.txnIds.single);
      },
    );

    test('a snooze and a custom category show up', () async {
      await addSpend('Kiran Store');
      final cat = await engine.createCategory(
        name: 'Pets',
        icon: 'pets',
        colorIndex: 0,
      );
      final other = await addSpend('Pet Shop');
      await engine.setCategory(other, cat.id);
      var q = (await questions()).single;
      expect(q.likely, ['groceries', cat.id, 'food', 'shopping']);
      await engine.snoozeQuestion(q.key);
      q = (await questions()).single;
      expect(q.snoozed, isTrue);
      await engine.deleteCategory(cat.id);
      q = (await questions()).single;
      // The payment moved to 'other', so that is now the most used.
      expect(q.likely, ['groceries', 'other', 'food', 'shopping']);
    });
  });

  group('watches do not share a stream', () {
    // drift shares a stream by its SQL text; each watch needs its own text
    // or the first subscriber decides which tables trigger a refresh.
    test('a snooze re-emits even when watchSettled subscribed first', () async {
      await addSpend('Kiran Store');
      final settledSub = engine.watchSettled().listen((_) {});
      addTearDown(settledSub.cancel);
      final emissions = <List<CategoryQuestion>>[];
      final sub = engine
          .watchCategoryQuestions(now: () => fixedNow)
          .listen(emissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      final before = emissions.length;
      await engine.snoozeQuestion('kiran store');
      await pumpEventQueue();
      expect(emissions.length, greaterThan(before));
    });

    test('a custom category re-emits even when watchSettled subscribed '
        'first', () async {
      await addSpend('Kiran Store');
      final settledSub = engine.watchSettled().listen((_) {});
      addTearDown(settledSub.cancel);
      final emissions = <List<CategoryQuestion>>[];
      final sub = engine
          .watchCategoryQuestions(now: () => fixedNow)
          .listen(emissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      final before = emissions.length;
      await engine.createCategory(name: 'Pets', icon: 'pets', colorIndex: 0);
      await pumpEventQueue();
      expect(emissions.length, greaterThan(before));
    });
  });
}
