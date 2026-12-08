@Tags(['benchmark'])
library;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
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
      final engine = await FincyEngine.open(
        executor: NativeDatabase.memory(),
        parserBundleJson: bundleJson(),
        merchantsJson: merchantsJson(),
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
      // ignore: avoid_print
      print(
        'classifyAll of 10000 P2P-heavy transactions took ${watch.elapsed}',
      );

      expect(watch.elapsed, lessThan(const Duration(milliseconds: 500)));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
