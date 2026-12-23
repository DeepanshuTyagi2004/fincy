@Tags(['benchmark'])
library;

import 'package:drift/drift.dart' show TableUpdateQuery, Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/classify/category_questions.dart'
    show buildCategoryQuestions;
import 'package:fincy_engine/src/classify/merchants.dart' show categoryKeys;
import 'package:test/test.dart';

import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;

import 'history_archive.dart';
import 'support.dart';

void main() {
  test(
    '10,000 admitted messages backfill within the budget',
    () async {
      final base = loadFixtures().firstWhere(
        (f) => f['name'] == 'hdfc_upi_sent',
      );
      final engine = await FincyEngine.open(
        executor: NativeDatabase.memory(),
        parserBundleJson: bundleJson(),
        merchantsJson: merchantsJson(),
        shopWordsJson: shopWordsJson(),
        fingerprintKey: List<int>.generate(32, (i) => i),
      );
      addTearDown(engine.close);
      final archive = FakeArchive([
        for (var i = 1; i <= 10000; i++)
          (id: i, sms: syntheticParsed(base, i, inboxId: i)),
      ]);

      final watch = Stopwatch()..start();
      final last = await engine.backfill(archive).last;
      watch.stop();
      // ignore: avoid_print
      print('backfill of 10000 messages took ${watch.elapsed}');

      expect(last.done, isTrue);
      expect(last.parsed, 10000);
      expect(watch.elapsed, lessThan(const Duration(seconds: 120)));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'classifyAll over 10,000 P2P-heavy transactions finishes within 0.5 s',
    () async {
      // The best of three, each on a fresh ledger: a busy machine only ever
      // adds time.
      var best = const Duration(days: 1);
      for (var run = 0; run < 3; run++) {
        final engine = await FincyEngine.open(
          executor: NativeDatabase.memory(),
          parserBundleJson: bundleJson(),
          merchantsJson: merchantsJson(),
          shopWordsJson: shopWordsJson(),
          fingerprintKey: List<int>.generate(32, (i) => i),
        );
        addTearDown(engine.close);
        await engine.setUserName('Asha Verma');
        final db = engine.database;
        const merchantNames = ['SWIGGY', 'ZOMATO', 'NETFLIX', 'UBER INDIA'];
        // Mostly payments to people (1,500 distinct names), some merchants,
        // credits, own-name payments and card bills.
        await db.batch(
          (b) => b.insertAll(db.transactions, [
            for (var i = 0; i < 10000; i++)
              TransactionsCompanion.insert(
                amountPaise: 1000 + (i % 400) * 100,
                direction: i % 10 == 9 ? 'credit' : 'debit',
                ledgerClass: i % 10 == 9 ? 'income' : 'spend',
                occurredAt: DateTime.utc(
                  2026,
                  1,
                  1,
                ).add(Duration(minutes: 20 * i)),
                bank: 'HDFC',
                accountLast4: Value(i % 2 == 0 ? '1111' : '2222'),
                counterparty: Value(switch (i % 20) {
                  0 => merchantNames[i ~/ 20 % merchantNames.length],
                  1 => 'ASHA VERMA',
                  2 => 'CRED CLUB',
                  _ => 'PERSON ${i % 1500}',
                }),
                method: 'upi',
              ),
          ]),
        );

        final watch = Stopwatch()..start();
        await engine.reclassify();
        watch.stop();
        if (watch.elapsed < best) best = watch.elapsed;
      }
      // ignore: avoid_print
      print('classifyAll of 10000 P2P-heavy transactions took $best');

      expect(best, lessThan(const Duration(milliseconds: 500)));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  for (final size in [10000, 30000]) {
    test(
      'an unchanged classify of $size transactions writes nothing',
      () async {
        final engine = await FincyEngine.open(
          executor: NativeDatabase.memory(),
          parserBundleJson: bundleJson(),
          merchantsJson: merchantsJson(),
          shopWordsJson: shopWordsJson(),
          fingerprintKey: List<int>.generate(32, (i) => i),
        );
        addTearDown(engine.close);
        final db = engine.database;
        await db.batch(
          (b) => b.insertAll(db.transactions, [
            for (var i = 0; i < size; i++)
              TransactionsCompanion.insert(
                amountPaise: 1000 + (i % 400) * 100,
                direction: i % 10 == 9 ? 'credit' : 'debit',
                ledgerClass: i % 10 == 9 ? 'income' : 'spend',
                occurredAt: DateTime.utc(
                  2026,
                  1,
                  1,
                ).add(Duration(minutes: 20 * i)),
                bank: 'HDFC',
                accountLast4: Value(i % 2 == 0 ? '1111' : '2222'),
                counterparty: Value('PERSON ${i % 1500}'),
                method: 'upi',
              ),
          ]),
        );
        final first = Stopwatch()..start();
        await engine.reclassify();
        first.stop();

        var writes = 0;
        final sub = db
            .tableUpdates(
              TableUpdateQuery.onAllTables([
                db.txnClassification,
                db.patternCandidates,
                db.txnGroups,
                db.scanIntents,
              ]),
            )
            .listen((_) => writes++);
        final clean = Stopwatch()..start();
        await engine.classifyIfDirty();
        clean.stop();
        final forced = Stopwatch()..start();
        await engine.reclassify();
        forced.stop();
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await sub.cancel();

        final more = Stopwatch()..start();
        await engine.ingest([
          for (var i = 0; i < 5; i++)
            smsOf(
              'Sent Rs.${20 + i}.00\nFrom HDFC Bank A/C *1111\nTo NEWCO$i\n'
              'On 05/12/26\nRef ${700000000000 + i}\nNot You?\n'
              'Call 18002586161/SMS BLOCK UPI to 7308080808',
              DateTime.utc(2027, 1, 1, i),
            ),
        ]);
        more.stop();
        // ignore: avoid_print
        print(
          '$size rows: full ${first.elapsedMilliseconds} ms, unchanged '
          'classifyIfDirty ${clean.elapsedMicroseconds} us, unchanged '
          'forced ${forced.elapsedMilliseconds} ms, +5 rows ingest and '
          'classify ${more.elapsedMilliseconds} ms',
        );

        expect(writes, 0);
        expect(clean.elapsedMilliseconds, lessThan(5));
        // Timing noise on shared CI runners: the forced run only has to stay
        // in the first run's range; `writes == 0` above is the real check.
        expect(forced.elapsed, lessThan(first.elapsed * 1.5));
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );
  }

  // Local targets are 20 ms and 10 ms (spec #134); CI runners are several
  // times slower, so the gate allows 3x and still catches a return to the
  // ~200 ms full classify.
  for (final (rows, added, limitMs) in [(30000, 5, 60), (10000, 1, 30)]) {
    test('+$added new rows on a $rows-row ledger: ingest and fast classify '
        'under $limitMs ms', () async {
      final engine = await FincyEngine.open(
        executor: NativeDatabase.memory(),
        parserBundleJson: bundleJson(),
        merchantsJson: merchantsJson(),
        shopWordsJson: shopWordsJson(),
        fingerprintKey: List<int>.generate(32, (i) => i),
        fullClassifyDelay: const Duration(hours: 1),
      );
      addTearDown(engine.close);
      final db = engine.database;
      await db.batch(
        (b) => b.insertAll(db.transactions, [
          for (var i = 0; i < rows; i++)
            TransactionsCompanion.insert(
              amountPaise: 1000 + (i % 400) * 100,
              direction: i % 10 == 9 ? 'credit' : 'debit',
              ledgerClass: i % 10 == 9 ? 'income' : 'spend',
              occurredAt: DateTime.utc(
                2026,
                1,
                1,
              ).add(Duration(minutes: 20 * i)),
              bank: 'HDFC',
              accountLast4: Value(i % 2 == 0 ? '1111' : '2222'),
              counterparty: Value('PERSON ${i % 1500}'),
              method: 'upi',
            ),
        ]),
      );
      await engine.reclassify();
      // The first reads after open pay for statement preparation and the
      // VM's warm-up; the app has done both before a live message.
      for (var warm = 0; warm < 3; warm++) {
        await engine.ingest([
          for (var i = 0; i < added; i++)
            smsOf(
              'Sent Rs.${60 + i + warm * 10}.00\nFrom HDFC Bank A/C *1111\n'
              'To WARM$i\nOn 05/12/26\nRef ${800000009000 + i + warm * 10}\n'
              'Not You?\nCall 18002586161/SMS BLOCK UPI to 7308080808',
              DateTime.utc(2026, 12, 30, i + warm * 5),
            ),
        ]);
      }
      engine.fastClassifyRuns = 0;

      final watch = Stopwatch()..start();
      await engine.ingest([
        for (var i = 0; i < added; i++)
          smsOf(
            'Sent Rs.${20 + i}.00\nFrom HDFC Bank A/C *1111\nTo NEWCO$i\n'
            'On 05/12/26\nRef ${800000000000 + i}\nNot You?\n'
            'Call 18002586161/SMS BLOCK UPI to 7308080808',
            DateTime.utc(2027, 1, 1, i),
          ),
      ]);
      watch.stop();
      // ignore: avoid_print
      print(
        '+$added rows on $rows: ingest and fast classify '
        '${watch.elapsedMilliseconds} ms',
      );

      expect(engine.fastClassifyRuns, 1);
      expect(watch.elapsedMilliseconds, lessThan(limitMs));
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  test('building 3,000 questions over 10,000 rows takes under 0.5 s', () {
    final now = DateTime.utc(2026, 12, 10, 6);
    final entries = [
      for (var i = 0; i < 10000; i++)
        LedgerEntry(
          id: i,
          amount: Paise(1000 + (i % 400) * 100),
          direction: Direction.debit,
          ledgerClass: LedgerClass.spend,
          occurredAt: now.subtract(Duration(hours: i % 2000)),
          bank: 'HDFC',
          method: PaymentMethod.upi,
          counterparty: 'Shop ${String.fromCharCode(97 + i % 26)}${i % 3000}',
          category: i % 3 == 0 ? 'food' : 'groceries',
          categorySource: i % 10 < 7
              ? CategorySource.userTxn
              : CategorySource.none,
        ),
    ];
    final watch = Stopwatch()..start();
    final questions = buildCategoryQuestions(
      words: loadShopWords(),
      entries: entries,
      snoozes: const {},
      payeeKeys: {for (final e in entries) e.id: 'shop ${e.id % 3000}'},
      categoryKeys: categoryKeys,
      now: now,
    );
    watch.stop();
    // ignore: avoid_print
    print('${questions.length} questions took ${watch.elapsedMilliseconds} ms');
    expect(questions, isNotEmpty);
    expect(watch.elapsedMilliseconds, lessThan(500));
  });
}
