import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/pipeline/classify_all.dart';
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

void main() {
  late FincyEngine engine;
  late FincyDatabase db;

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
    db = engine.database;
  });

  tearDown(() => engine.close());

  final fixtures = loadFixtures();
  IncomingSms fixtureSms(String name) =>
      smsFromFixture(fixtures.firstWhere((f) => f['name'] == name));

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  Future<LedgerEntry> entry(int id) async =>
      (await ledger()).firstWhere((e) => e.id == id);

  /// Inserts a row as the ingest step would, at [at] UTC.
  Future<int> addTxn(
    Direction direction,
    int rupees,
    DateTime at, {
    String bank = 'HDFC',
    String? account,
    String? counterparty,
    String? upiId,
  }) => db
      .into(db.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: rupees * 100,
          direction: direction.name,
          ledgerClass: direction == Direction.debit
              ? LedgerClass.spend.name
              : LedgerClass.income.name,
          occurredAt: at,
          bank: bank,
          accountLast4: Value(account),
          counterparty: Value(counterparty),
          upiId: Value(upiId),
          method: PaymentMethod.upi.name,
        ),
      );

  final noon = DateTime.utc(2026, 12, 5, 6);

  /// A debit from one own account and a credit to another, 10 minutes apart.
  Future<(int, int)> addPair() async => (
    await addTxn(Direction.debit, 5000, noon, account: '1111'),
    await addTxn(
      Direction.credit,
      5000,
      noon.add(const Duration(minutes: 10)),
      bank: 'SBI',
      account: '2222',
    ),
  );

  test('a self-transfer pair is out of spend and income', () async {
    final (debit, credit) = await addPair();
    await addTxn(Direction.debit, 300, noon, counterparty: 'CORNER SHOP');
    await engine.reclassify();

    final summary = await engine.monthSummary(2026, 12);
    expect(summary.spend, const Paise(30000));
    expect(summary.income, const Paise(0));
    final out = await entry(debit);
    expect(out.ledgerClass, LedgerClass.transfer);
    expect(out.transfer, TransferKind.pair);
    expect((await entry(credit)).transfer, TransferKind.pair);
  });

  test(
    'undo keeps a pair in spend after a later import and reclassify',
    () async {
      final (debit, credit) = await addPair();
      await engine.reclassify();
      await engine.setTransfer(debit, isTransfer: false);
      expect((await entry(debit)).ledgerClass, LedgerClass.spend);
      // The other leg is freed too: its partner is no longer a candidate.
      expect((await entry(credit)).ledgerClass, LedgerClass.income);

      final base = fixtures.firstWhere((f) => f['name'] == 'hdfc_upi_sent');
      await engine
          .catchUp(
            FakeArchive([(id: 1, sms: syntheticParsed(base, 1, inboxId: 1))]),
          )
          .drain<void>();
      await engine.ingest([fixtureSms('hdfc_card_spent')]);
      await engine.reclassify();
      expect((await entry(debit)).ledgerClass, LedgerClass.spend);
      expect((await entry(credit)).ledgerClass, LedgerClass.income);
    },
  );

  test('mark as self-transfer works on any payment', () async {
    final id = await addTxn(
      Direction.debit,
      900,
      noon,
      counterparty: 'RAVI KUMAR',
    );
    await engine.reclassify();
    expect((await entry(id)).ledgerClass, LedgerClass.spend);

    await engine.setTransfer(id, isTransfer: true);
    final marked = await entry(id);
    expect(marked.ledgerClass, LedgerClass.transfer);
    expect(marked.transfer, TransferKind.user);
    expect((await engine.monthSummary(2026, 12)).spend, const Paise(0));
  });

  test('a card bill payment does not double count card purchases', () async {
    await engine.ingest([
      fixtureSms('hdfc_card_spent'),
      fixtureSms('hdfc_card_payment'),
    ]);
    final entries = await ledger();
    final bill = entries.singleWhere((e) => e.transfer != null);
    expect(bill.transfer, TransferKind.cardBill);
    expect(bill.direction, Direction.credit);
    final purchase = entries.singleWhere((e) => e.transfer == null);
    final summary = await engine.monthSummary(2026, 12);
    expect(summary.spend, purchase.amount);
    expect(summary.income, const Paise(0));
  });

  test('Swiggy is food with merchant name and source merchant', () async {
    await engine.ingest([fixtureSms('hdfc_upi_sent')]);
    final swiggy = (await ledger()).singleWhere(
      (e) => e.merchantName == 'Swiggy',
    );
    expect(swiggy.category, 'food');
    expect(swiggy.categorySource, CategorySource.merchant);
  });

  test('a user payee rule beats the merchant directory', () async {
    await engine.ingest([fixtureSms('hdfc_upi_sent')]);
    await engine.upsertRule('swiggy', 'shopping');
    final swiggy = (await ledger()).single;
    expect(swiggy.category, 'shopping');
    expect(swiggy.categorySource, CategorySource.userRule);
    await engine.removeRule('swiggy');
    expect((await ledger()).single.category, 'food');
  });

  /// 12 weekday payments to 12 different people, 8 to 9 am IST, ending the
  /// week of 2026-11-02 (a Monday).
  Future<List<int>> addRides() async => [
    for (var i = 0; i < 12; i++)
      await addTxn(
        Direction.debit,
        100 + i * 10,
        DateTime.utc(
          2026,
          11,
          2 - 7 * (i % 4) + (i % 5),
          2,
          30 + i,
        ).add(Duration(hours: i % 2)),
        counterparty: 'PERSON $i',
      ),
  ];

  PatternRow? row(List<PatternRow> rows, PatternKind kind) =>
      rows.where((r) => r.kind == kind.name).firstOrNull;

  Future<List<PatternRow>> patternRows() =>
      db.select(db.patternCandidates).get();

  test('a user category beats the merchant and a confirmed pattern', () async {
    final rides = await addRides();
    final swiggy = await addTxn(
      Direction.debit,
      120,
      DateTime.utc(2026, 11, 2, 3),
      counterparty: 'SWIGGY',
    );
    await engine.reclassify();
    final candidate = row(await patternRows(), PatternKind.rides)!;
    expect(candidate.status, PatternStatus.suggested.name);
    await (db.update(
      db.patternCandidates,
    )..where((p) => p.id.equals(candidate.id))).write(
      PatternCandidatesCompanion(status: Value(PatternStatus.confirmed.name)),
    );
    await engine.reclassify();

    final first = await entry(rides.first);
    expect(first.category, 'transport');
    expect(first.categorySource, CategorySource.pattern);
    expect(first.patternId, candidate.id);
    // A confirmed pattern never overrides a merchant.
    expect((await entry(swiggy)).categorySource, CategorySource.merchant);

    await engine.setCategory(rides.first, ' Health ');
    await engine.setCategory(swiggy, 'shopping');
    final fixed = await entry(rides.first);
    expect(fixed.category, 'health');
    expect(fixed.categorySource, CategorySource.userTxn);
    expect((await entry(swiggy)).category, 'shopping');
    expect(() => engine.setCategory(swiggy, ' '), throwsArgumentError);
    // Reclassifying again keeps the decision.
    await engine.reclassify();
    expect((await entry(rides.first)).categorySource, CategorySource.userTxn);
  });

  test('a driver paid often keeps the rides paid while new', () async {
    await addRides();
    await engine.reclassify();
    final candidate = row(await patternRows(), PatternKind.rides)!;
    await engine.confirmPattern(candidate.id);
    // Three more weekday rides with one new driver: 8:30 IST.
    final same = [
      for (final d in [23, 24, 25])
        await addTxn(
          Direction.debit,
          100,
          DateTime.utc(2026, 11, d, 3),
          counterparty: 'RAJU AUTO',
        ),
    ];
    await engine.reclassify();
    expect(
      [for (final id in same) (await entry(id)).category],
      ['transport', 'transport', 'other'],
    );
  });

  test('a credit with no income word is other income', () async {
    final credit = await addTxn(
      Direction.credit,
      700,
      noon,
      counterparty: 'SWIGGY',
    );
    await engine.reclassify();
    expect((await entry(credit)).category, 'other_income');
    expect((await entry(credit)).categorySource, CategorySource.none);
    expect((await entry(credit)).merchantName, 'Swiggy');
    await engine.setCategory(credit, 'refund');
    expect((await entry(credit)).category, 'refund');
    expect((await entry(credit)).categorySource, CategorySource.userTxn);
  });

  test('a name keyword categorises an unknown shop', () async {
    final id = await addTxn(
      Direction.debit,
      80,
      noon,
      counterparty: 'RAMS MEDICAL',
    );
    await engine.reclassify();
    expect((await entry(id)).category, 'health');
    expect((await entry(id)).categorySource, CategorySource.keyword);
  });

  test('a generic-fallback row is unsure until looks-right', () async {
    await engine.ingest([
      fixtureSms('generic_unlisted_sender_with_account'),
      fixtureSms('hdfc_card_spent'),
    ]);
    // The unlisted-sender guess is held in review and is still unsure: the
    // month count and the unsure list agree.
    expect((await engine.monthSummary(2026, 12)).unsure, 1);
    final unsure = (await ledger()).singleWhere((e) => e.unsure);
    expect(unsure.showsUnsure, isTrue);
    expect(unsure.looksRightConfirmed, isFalse);

    await engine.confirmLooksRight(unsure.id);
    expect((await engine.monthSummary(2026, 12)).unsure, 0);
    final after = await entry(unsure.id);
    expect(after.unsure, isFalse);
    expect(after.looksRightConfirmed, isTrue);
  });

  test('Undo of a category change takes its looks-right back too', () async {
    await engine.ingest([fixtureSms('generic_unlisted_sender_with_account')]);
    final held = (await ledger()).single;
    final before = await engine.captureAnswer(held.id);
    await engine.setCategory(held.id, 'food');
    await engine.confirmLooksRight(held.id);
    await engine.restoreAnswer(before);
    final after = await entry(held.id);
    expect(after.looksRightConfirmed, isFalse);
    expect(after.ledgerClass, LedgerClass.needsReview);

    // A mark that was there before the change stays.
    await engine.confirmLooksRight(held.id);
    final confirmed = await engine.captureAnswer(held.id);
    await engine.setCategory(held.id, 'food');
    await engine.restoreAnswer(confirmed);
    expect((await entry(held.id)).looksRightConfirmed, isTrue);
  });

  test('budgets count effective spend only', () async {
    final (debit, _) = await addPair();
    await addTxn(Direction.debit, 300, noon, counterparty: 'RAMS MEDICAL');
    await engine.setBudget(monthlyPaise: 100000);
    await engine.setBudget(category: 'health', monthlyPaise: 100000);
    await engine.reclassify();

    List<int> spent(List<BudgetUsage> usage) => [
      for (final u in usage) u.spent.value,
    ];
    expect(spent(await engine.budgetUsage(2026, 12)), [30000, 30000]);
    await engine.setTransfer(debit, isTransfer: false);
    expect(spent(await engine.budgetUsage(2026, 12)), [530000, 30000]);
  });

  test('recurring defaults to the current time', () async {
    // No clock given: payees are judged against now, so a fresh run of
    // monthly payments ending this month is found.
    final now = DateTime.now().toUtc();
    for (final back in [62, 31, 0]) {
      await addTxn(
        Direction.debit,
        15000,
        now.subtract(Duration(days: back)),
        counterparty: 'LANDLORD',
      );
    }
    await engine.reclassify();
    expect(await engine.recurring(), hasLength(1));
  });

  test('recurring ignores transfers', () async {
    final ids = [
      for (final month in [9, 10, 11])
        await addTxn(
          Direction.debit,
          15000,
          DateTime.utc(2026, month, 3, 5),
          counterparty: 'LANDLORD',
        ),
    ];
    await engine.reclassify();
    // A fixed clock: recurring drops payees not seen within 35 days.
    final now = DateTime.utc(2026, 11, 20);
    expect(await engine.recurring(nowUtc: now), hasLength(1));
    await engine.setTransfer(ids.first, isTransfer: true);
    expect(await engine.recurring(nowUtc: now), isEmpty);
  });

  test(
    'own-name rule is off without a user name and on after setUserName',
    () async {
      final id = await addTxn(
        Direction.debit,
        900,
        noon,
        counterparty: 'ASHA DEVI RAO',
      );
      await engine.reclassify();
      expect((await entry(id)).ledgerClass, LedgerClass.spend);

      await engine.setUserName(' Asha Rao ');
      final own = await entry(id);
      expect(own.ledgerClass, LedgerClass.transfer);
      expect(own.transfer, TransferKind.ownName);

      await engine.setUserName('Asha Rao');
      expect((await entry(id)).ledgerClass, LedgerClass.transfer);
      await engine.setUserName('  ');
      expect((await entry(id)).ledgerClass, LedgerClass.spend);
    },
  );

  test('an unknown-direction row stays in review', () async {
    final id = await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: 100,
            direction: Direction.unknown.name,
            ledgerClass: LedgerClass.needsReview.name,
            occurredAt: noon,
            bank: 'HDFC',
            counterparty: const Value('SWIGGY'),
            method: PaymentMethod.other.name,
          ),
        );
    await engine.reclassify();
    final held = await entry(id);
    expect(held.ledgerClass, LedgerClass.needsReview);
    expect(held.category, 'other');
    // Only a user decision moves it.
    await engine.setTransfer(id, isTransfer: true);
    expect((await entry(id)).ledgerClass, LedgerClass.transfer);
  });

  test('a row never classified falls back to ingest class and rules', () async {
    final id = await addTxn(Direction.debit, 100, noon, counterparty: 'KIOSK');
    await engine.upsertRule('kiosk', 'food');
    await db.delete(db.txnClassification).go();
    final fallback = await entry(id);
    expect(fallback.ledgerClass, LedgerClass.spend);
    expect(fallback.category, 'food');
    expect(fallback.categorySource, CategorySource.userRule);
    await engine.removeRule('kiosk');
    await db.delete(db.txnClassification).go();
    expect((await entry(id)).categorySource, CategorySource.none);
  });

  group('pattern candidates', () {
    final now = DateTime.utc(2026, 12, 7, 6);

    Future<void> run(DateTime at) => classifyAll(
      db,
      merchants: engine.merchants,
      words: loadShopWords(),
      templates: const {},
      nowUtc: at,
    );

    Future<PatternRow> rides() async =>
        row(await patternRows(), PatternKind.rides)!;

    Future<void> setRow(PatternRow r, PatternCandidatesCompanion c) =>
        (db.update(
          db.patternCandidates,
        )..where((p) => p.id.equals(r.id))).write(c);

    test('a dismissal holds for 60 days, then the pattern returns', () async {
      await addRides();
      await run(now);
      final found = await rides();
      expect(found.status, PatternStatus.suggested.name);
      expect(
        PatternRule.fromJson(
          jsonDecode(found.ruleJson!) as Map<String, Object?>,
        ).scope,
        PayeeScope.newPayees,
      );

      await setRow(
        found,
        PatternCandidatesCompanion(
          status: Value(PatternStatus.dismissed.name),
          dismissedAt: Value(now),
          dismissedEvidence: Value(found.evidence),
        ),
      );
      await run(now.add(const Duration(days: 59)));
      var after = await rides();
      expect(after.status, PatternStatus.dismissed.name);
      expect(after.dismissedEvidence, found.evidence);

      await run(now.add(const Duration(days: 60)));
      after = await rides();
      expect(after.status, PatternStatus.suggested.name);
      expect(after.dismissedAt, isNull);
    });

    test('a dismissal ends early once the evidence doubles', () async {
      await addRides();
      await run(now);
      final found = await rides();
      await setRow(
        found,
        PatternCandidatesCompanion(
          status: Value(PatternStatus.dismissed.name),
          dismissedAt: Value(now),
          dismissedEvidence: Value(found.evidence ~/ 2 + 1),
        ),
      );
      await run(now);
      expect((await rides()).status, PatternStatus.dismissed.name);
      await setRow(
        found,
        PatternCandidatesCompanion(
          dismissedEvidence: Value(found.evidence ~/ 2),
        ),
      );
      await run(now);
      expect((await rides()).status, PatternStatus.suggested.name);
    });

    test(
      'confirmed and off rows are kept, stale suggestions are dropped',
      () async {
        await addRides();
        await run(now);
        final found = await rides();
        await setRow(
          found,
          PatternCandidatesCompanion(status: Value(PatternStatus.off.name)),
        );
        Future<void> seed(String id, PatternStatus status) => db
            .into(db.patternCandidates)
            .insert(
              PatternCandidatesCompanion.insert(
                id: id,
                kind: PatternKind.regularPayee.name,
                status: status.name,
                evidence: 9,
                factsJson: '{}',
                updatedAt: now,
              ),
            );
        await seed('gone', PatternStatus.suggested);
        await seed('gone-insight', PatternStatus.insight);
        await seed('kept-confirmed', PatternStatus.confirmed);
        await seed('kept-dismissed', PatternStatus.dismissed);
        await run(now);

        final ids = {for (final r in await patternRows()) r.id: r.status};
        expect(ids[found.id], PatternStatus.off.name);
        expect(ids['kept-confirmed'], PatternStatus.confirmed.name);
        expect(ids['kept-dismissed'], PatternStatus.dismissed.name);
        expect(ids.containsKey('gone'), isFalse);
        expect(ids.containsKey('gone-insight'), isFalse);
      },
    );

    test('an insight pattern is always an insight', () async {
      await addRides();
      await run(now);
      final insights = [
        for (final r in await patternRows())
          if (r.ruleJson == null) r,
      ];
      expect(insights, isNotEmpty);
      expect(
        insights.every((r) => r.status == PatternStatus.insight.name),
        isTrue,
      );
      await run(now);
      expect(
        (await patternRows()).where((r) => r.ruleJson == null).length,
        insights.length,
      );
    });
  });
}
