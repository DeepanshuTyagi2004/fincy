import 'package:drift/drift.dart' show Value;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;
import 'package:fincy_engine/src/classify/classifier.dart';
import 'package:fincy_engine/src/domain/transaction.dart';
import 'package:fincy_engine/src/parse/credit_hint.dart';
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

/// What a credit's own wording says it is: parsed, stored, classified.
void main() {
  group('creditHintOf', () {
    const cases = {
      'Rs 499 refund issued to your a/c': CreditHint.refund,
      'Txn reversed. Rs 499 credited': CreditHint.refund,
      'Interest credited Rs 12.00 to a/c XX1234': CreditHint.interest,
      'Rs 12 credited INT.PD 01-12': CreditHint.interest,
      'Rs 12 credited int cr': CreditHint.interest,
      'Rs 50 cashback credited': CreditHint.cashback,
      'Rs 50 cash back credited': CreditHint.cashback,
      'Rs 50000 credited SAL CR ACME': CreditHint.salary,
      'Salary Rs 50000 credited': CreditHint.salary,
      'Rs 90 dividend credited': CreditHint.dividend,
      'Rs 900 credited, redemption proceeds': CreditHint.dividend,
    };
    cases.forEach((text, hint) {
      test(text, () => expect(creditHintOf(text, Direction.credit), hint));
    });

    test('plain credits and interest rate talk have no hint', () {
      expect(creditHintOf('Rs 100 credited', Direction.credit), isNull);
      expect(
        creditHintOf('credited; interest rate 7%', Direction.credit),
        isNull,
      );
    });

    test('salary account, div and other lookalikes are no hint', () {
      expect(
        creditHintOf('Rs 5 credited to your salary a/c', Direction.credit),
        isNull,
      );
      expect(creditHintOf('Rs 5 credited, div', Direction.credit), isNull);
    });

    test('only the first sentence counts: footers say nothing', () {
      for (final text in [
        'Rs 100 credited to a/c XX1234. Get cashback on UPI payments',
        'Rs 100 credited to a/c XX1234\nFor refund queries call 1800',
        'Rs 100.00 credited to A/c. XX1234 on 05-12-26. Earn interest on FD',
      ]) {
        expect(creditHintOf(text, Direction.credit), isNull, reason: text);
      }
      expect(
        creditHintOf('Rs 100.50 credited to A/c. XX1 SAL CR', Direction.credit),
        CreditHint.salary,
      );
    });

    test('an abbreviation with a full stop does not end the sentence', () {
      const cases = {
        'Your A/c No. XX1234 is credited with Rs 50 interest':
            CreditHint.interest,
        'Ref No. 123 cashback credited Rs 20': CreditHint.cashback,
        'Dear Mr. Rao, salary credited Rs 900': CreditHint.salary,
      };
      for (final MapEntry(:key, :value) in cases.entries) {
        expect(creditHintOf(key, Direction.credit), value, reason: key);
      }
    });

    test('a debit or unknown direction never has a hint', () {
      expect(creditHintOf('refund salary', Direction.debit), isNull);
      expect(creditHintOf('refund salary', Direction.unknown), isNull);
    });
  });

  test('every hint sets its income category in classify', () {
    const expected = {
      CreditHint.refund: 'refund',
      CreditHint.interest: 'interest',
      CreditHint.cashback: 'cashback',
      CreditHint.salary: 'salary',
      CreditHint.dividend: 'investment_returns',
    };
    for (final MapEntry(key: hint, value: category) in expected.entries) {
      final r = classify(
        ClassInput(
          id: 1,
          amount: const Paise(100),
          direction: Direction.credit,
          ingestClass: LedgerClass.income,
          occurredAt: DateTime.utc(2026, 12, 5),
          creditHint: hint,
        ),
        words: loadShopWords(),
      );
      expect((r.category, r.source), (category, CategorySource.keyword));
    }
  });

  group('end to end', () {
    late FincyEngine engine;
    final at = DateTime.utc(2026, 12, 5, 6);

    setUp(() async => engine = await openTestEngine());
    tearDown(() => engine.close());

    Future<(String, CategorySource)> read(String body) async {
      await engine.ingest([smsOf(body, at)]);
      await engine.reclassify();
      final e = (await engine.watchLedger().first).single;
      return (e.category, e.categorySource);
    }

    test('interest with no payer is interest', () async {
      expect(await read('Interest credited Rs 12.00 to a/c XX1234'), (
        'interest',
        CategorySource.keyword,
      ));
    });

    test('a reversal credit is a refund', () async {
      expect(
        await read('Refund of Rs 499.00 credited to a/c XX1234 for order'),
        ('refund', CategorySource.keyword),
      );
    });

    test('SAL CR is salary', () async {
      expect(await read('Rs 50000.00 credited to a/c XX1234 SAL CR'), (
        'salary',
        CategorySource.keyword,
      ));
    });

    test('the hint beats a conflicting name word', () async {
      expect(
        await read('Rs 80.00 refund credited to a/c XX1234 from ACME SALARY'),
        ('refund', CategorySource.keyword),
      );
    });

    test('a rescan fills the hint of a row read before it existed', () async {
      final message = smsOf('Interest credited Rs 12.00 to a/c XX1234', at);
      await engine.ingest([message]);
      final db = engine.database;
      await db
          .update(db.transactions)
          .write(const TransactionsCompanion(creditHint: Value(null)));
      await engine.reclassify();
      // With no hint and no payee, the generic reading waits in review (#166).
      expect(
        (await engine.watchLedger().first).single.ledgerClass,
        LedgerClass.needsReview,
      );
      await engine.rescan(FakeArchive([(id: 1, sms: message)])).drain<void>();
      final e = (await engine.watchLedger().first).single;
      expect(
        (e.ledgerClass, e.category, e.categorySource),
        (LedgerClass.income, 'interest', CategorySource.keyword),
      );
    });

    test('a second message of the row fills a missing hint', () async {
      await engine.ingest([
        smsOf('Rs 12.00 credited to a/c XX1234 UPI Ref 4000000001', at),
        smsOf(
          'Interest credited Rs 12.00 to a/c XX1234 UPI Ref 4000000001',
          at.add(const Duration(minutes: 1)),
        ),
      ]);
      await engine.reclassify();
      final rows = await engine.watchLedger().first;
      expect(rows, hasLength(1));
      expect(rows.single.category, 'interest');
    });

    test('a debit never gets a hint', () async {
      final (category, _) = await read(
        'Rs 80.00 debited from a/c XX1234 refund desk',
      );
      expect(incomeCategoryKeys, isNot(contains(category)));
    });

    test('the user beats the hint', () async {
      await engine.ingest([
        smsOf('Interest credited Rs 12.00 to a/c XX1234', at),
      ]);
      await engine.reclassify();
      final id = (await engine.watchLedger().first).single.id;
      await engine.setCategory(id, 'other_income');
      final e = (await engine.watchLedger().first).single;
      expect(
        (e.category, e.categorySource),
        ('other_income', CategorySource.userTxn),
      );
    });
  });
}
