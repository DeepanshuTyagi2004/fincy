import 'package:drift/drift.dart' show Value;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/classify/income_words.dart';
import 'package:fincy_engine/src/classify/learned_words.dart';
import 'package:fincy_engine/src/pipeline/classify_all.dart' show sampleOf;
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Categories for received money: keys, levels, guesses, learning.
void main() {
  late FincyEngine engine;
  late FincyDatabase db;
  final noon = DateTime.utc(2026, 12, 5, 6);
  var ref = 0;

  setUp(() async {
    engine = await openTestEngine();
    db = engine.database;
  });
  tearDown(() => engine.close());

  /// A payment a message made: it has a source event, unlike a typed-in one.
  Future<int> add(
    String? name, {
    Direction direction = Direction.credit,
    String? upiId,
  }) async {
    final id = await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: (500 + ++ref) * 100,
            direction: direction.name,
            ledgerClass: direction == Direction.debit
                ? LedgerClass.spend.name
                : LedgerClass.income.name,
            occurredAt: noon.add(Duration(days: ref)),
            bank: 'HDFC',
            counterparty: Value(name),
            upiId: Value(upiId),
            method: PaymentMethod.upi.name,
          ),
        );
    final event = await db
        .into(db.sourceEvents)
        .insert(
          SourceEventsCompanion.insert(
            sender: 'VM-HDFCBK',
            fingerprint: 'fp$ref',
            receivedAt: noon,
            outcome: 'parsed',
          ),
        );
    await db
        .into(db.txnEvents)
        .insert(TxnEventsCompanion.insert(txnId: id, eventId: event));
    return id;
  }

  Future<(String, CategorySource)> sorted(int id) async {
    final e = (await engine.watchLedger().first).firstWhere((e) => e.id == id);
    return (e.category, e.categorySource);
  }

  group('words in the payer name', () {
    const cases = {
      'REFUND FROM AMAZON': 'refund',
      'Amazon Reversal': 'refund',
      'HDFC INTEREST CREDIT': 'interest',
      'INT PD SAVINGS': 'interest',
      'INT.CR 12': 'interest',
      'FLIPKART CASHBACK': 'cashback',
      'Cash Back Reward': 'cashback',
      'HDFC MUTUAL FUND': 'investment_returns',
      'ZERODHA DIVIDEND': 'investment_returns',
      'SBI MF REDEMPTION': 'investment_returns',
      'MUTUAL FUND': 'investment_returns',
      'ACME SALARY': 'salary',
      'ACME SAL CR': 'salary',
    };
    cases.forEach((name, category) {
      test('$name is $category', () async {
        final id = await add(name);
        await engine.reclassify();
        expect(await sorted(id), (category, CategorySource.keyword));
      });
    });

    test('no word is other income, with no source', () async {
      final id = await add('RAVI KUMAR');
      final none = await add(null);
      await engine.reclassify();
      expect(await sorted(id), ('other_income', CategorySource.none));
      expect(await sorted(none), ('other_income', CategorySource.none));
    });

    test('a word in a debit payer does not set an income category', () async {
      final id = await add('REFUND DESK', direction: Direction.debit);
      await engine.reclassify();
      expect((await sorted(id)).$1, isNot(anyOf(incomeCategoryKeys)));
    });

    test('a bare SAL or MF is a name, not a word', () {
      expect(incomeWordCategory('Sal Khan'), isNull);
      expect(incomeWordCategory('MF Husain'), isNull);
      expect(incomeWordCategory('SALARY'), 'salary');
    });

    test('a learned payer beats a name word, the hint beats both', () async {
      final a = await add('SALARY CLUB');
      await engine.setCategory(a, 'from_people');
      final b = await add('SALARY CLUB');
      await engine.reclassify();
      expect(await sorted(b), ('from_people', CategorySource.learned));
    });

    test('a tie across categories matches none', () {
      expect(incomeWordCategory('SALARY REFUND'), isNull);
      expect(incomeWordCategory('INT PD REFUND'), 'interest');
    });
  });

  group('the user and learning', () {
    test('a salary the user sets is learned for the same payer', () async {
      final first = await add('ACME TECH SOLUTIONS PVT LTD');
      await engine.setCategory(first, 'salary');
      expect(await sorted(first), ('salary', CategorySource.userTxn));
      final second = await add('ACME TECH SOLUTIONS PVT LTD');
      await engine.reclassify();
      expect(await sorted(second), ('salary', CategorySource.learned));
      final other = await add('OTHER TECH SOLUTIONS PVT LTD');
      await engine.reclassify();
      expect(await sorted(other), ('other_income', CategorySource.none));
    });

    test('a friend is learned for the same payer, not by words', () async {
      final a = await add('ZORBLATT SHARMA', upiId: 'zs@okhdfc');
      await engine.setCategory(a, 'from_people');
      final again = await add('ZORBLATT SHARMA', upiId: 'zs@okhdfc');
      final b = await add('ZORBLATT ONE');
      await engine.setCategory(b, 'from_people');
      final c = await add('ZORBLATT THREE');
      await engine.reclassify();
      expect(await sorted(again), ('from_people', CategorySource.learned));
      expect(await sorted(c), ('other_income', CategorySource.none));
    });

    test('a payer put in two categories is not learned', () async {
      final a = await add('MIXED PAYER');
      await engine.setCategory(a, 'salary');
      final b = await add('MIXED PAYER');
      await engine.setCategory(b, 'refund');
      final c = await add('MIXED PAYER');
      await engine.reclassify();
      expect(await sorted(c), ('other_income', CategorySource.none));
    });

    test('two payers teach an income word', () async {
      final a = await add('ZORBLATT ONE');
      final b = await add('ZORBLATT TWO');
      await engine.setCategory(a, 'cashback');
      await engine.setCategory(b, 'cashback');
      final c = await add('ZORBLATT THREE');
      await engine.reclassify();
      expect(await sorted(c), ('cashback', CategorySource.learned));
    });

    test('spend choices never teach income, nor income teach spend', () async {
      final d1 = await add('QUIXTAR ONE', direction: Direction.debit);
      final d2 = await add('QUIXTAR TWO', direction: Direction.debit);
      await engine.setCategory(d1, 'food');
      await engine.setCategory(d2, 'food');
      final credit = await add('QUIXTAR THREE');
      final c1 = await add('VORLAX ONE');
      final c2 = await add('VORLAX TWO');
      await engine.setCategory(c1, 'refund');
      await engine.setCategory(c2, 'refund');
      final debit = await add('VORLAX THREE', direction: Direction.debit);
      await engine.reclassify();
      expect(await sorted(credit), ('other_income', CategorySource.none));
      expect(await sorted(debit), ('other', CategorySource.none));
    });

    test(
      'a spend key cannot be set on a credit, nor income on a debit',
      () async {
        final credit = await add('ACME');
        final debit = await add('SHOP', direction: Direction.debit);
        await expectLater(
          engine.setCategory(credit, 'food'),
          throwsArgumentError,
        );
        await expectLater(
          engine.setCategory(debit, 'salary'),
          throwsArgumentError,
        );
        await engine.reclassify();
        expect((await sorted(credit)).$1, 'other_income');
      },
    );

    test('a payee rule of the wrong direction is ignored', () async {
      await engine.upsertRule('swiggy', 'food');
      final credit = await add('SWIGGY');
      final debit = await add('SWIGGY', direction: Direction.debit);
      await engine.reclassify();
      expect(await sorted(credit), ('other_income', CategorySource.none));
      expect(await sorted(debit), ('food', CategorySource.userRule));
      await engine.upsertRule('acme', 'salary');
      final pay = await add('ACME');
      final acmeDebit = await add('ACME', direction: Direction.debit);
      await engine.reclassify();
      expect(await sorted(pay), ('salary', CategorySource.userRule));
      expect((await sorted(acmeDebit)).$1, 'other');
    });

    test('a held credit takes no spend key from a payee rule', () async {
      await engine.upsertRule('swiggy', 'food');
      final id = await add('SWIGGY');
      await (db.update(db.transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(ledgerClass: Value(LedgerClass.needsReview.name)),
      );
      await engine.reclassify();
      expect((await sorted(id)).$1, isNot('food'));
    });

    test('a UPI-only payer is learned', () async {
      final a = await add(null, upiId: 'who@okicici');
      await engine.setCategory(a, 'salary');
      final b = await add(null, upiId: 'who@okicici');
      await engine.reclassify();
      expect(await sorted(b), ('salary', CategorySource.learned));
    });

    test('an unknown id is left to the later steps', () async {
      await engine.setCategory(9999, 'food');
    });
  });

  group('totals', () {
    test('a category never moves money between spend and income', () async {
      final credit = await add('ACME TECH PVT LTD');
      final before = (await engine.watchLedger().first).single;
      await engine.setCategory(credit, 'salary');
      final after = (await engine.watchLedger().first).single;
      expect(after.ledgerClass, before.ledgerClass);
      expect(after.amount, before.amount);
      expect(after.ledgerClass, LedgerClass.income);
    });
  });

  group('guess', () {
    test('a company-like payer is salary', () {
      for (final n in [
        'ACME TECH SOLUTIONS PVT LTD',
        'Zeta Services',
        'Foo Technologies',
        'Bar LLP',
        'Baz India',
        'Quux Limited',
      ]) {
        final g = guessIncomeCategory(counterparty: n);
        expect(
          (g.category, g.reason),
          ('salary', GuessReason.company),
          reason: n,
        );
      }
    });

    test('a person or a phone number is from friends and family', () {
      for (final g in [
        guessIncomeCategory(counterparty: 'Ravi Kumar'),
        guessIncomeCategory(upiId: '9876543210@ybl'),
      ]) {
        expect((g.category, g.reason), ('from_people', GuessReason.person));
      }
    });

    test('anything else is no guess', () {
      for (final g in [
        guessIncomeCategory(),
        guessIncomeCategory(counterparty: 'ZED'),
        guessIncomeCategory(counterparty: 'R2 D2 X', upiId: 'a@b'),
      ]) {
        expect((g.category, g.reason), (null, GuessReason.none));
      }
    });
  });

  group('learning units', () {
    final words = loadShopWords();

    LearnSample s(String name, String category) => LearnSample(
      payeeKey: name.toLowerCase(),
      cleanedName: name,
      category: category,
    );

    test('learnBySide keeps the sides apart', () {
      final l = learnBySide([
        s('ZORBLATT ONE', 'food'),
        s('ZORBLATT TWO', 'food'),
        s('QUIXTAR THREE', 'refund'),
        s('QUIXTAR FOUR', 'refund'),
        s('VORLAX', 'from_people'),
        s('VORLAX', 'from_people'),
      ], words);
      expect(l.spend, {'ZORBLATT': 'food'});
      expect(l.income, {'QUIXTAR': 'refund'});
      expect(l.payers, {
        'quixtar three': 'refund',
        'quixtar four': 'refund',
        'vorlax': 'from_people',
      });
    });

    test('sampleOf drops the wrong direction', () {
      LearnSample? of(String c, {required bool income}) =>
          sampleOf(name: 'X Y', upiId: null, category: c, income: income);
      expect(of('food', income: false), isNotNull);
      expect(of('refund', income: true), isNotNull);
      expect(of('food', income: true), isNull);
      expect(of('refund', income: false), isNull);
    });
  });
}
