import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'support.dart';

/// The part of the user's own split share paid some other way (audit #96,
/// decision #203): a linked cash entry beside the payment.
void main() {
  late FincyEngine engine;

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  final day = DateTime.utc(2026, 12, 5, 6);

  /// A ₹500 UPI payment to Barbeque Nation.
  Future<int> dinner() async {
    await engine.ingest([
      smsOf(
        'Rs 500.00 debited from A/c XX1234 to BARBEQUE NATION. UPI Reference '
        'number 634511111111',
        day,
      ),
    ]);
    return (await engine.watchLedger().first).single.id;
  }

  /// The user's ₹600 share of an ₹800 bill.
  Future<void> split(int txn, {int share = 600, int of = 800}) =>
      engine.setSplitShare(
        txn,
        splitId: 's1',
        myShare: Paise(share * 100),
        splitAmount: Paise(of * 100),
      );

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  Future<List<LedgerEntry>> cash() async => [
    for (final e in await ledger())
      if (e.cashPartOf != null) e,
  ];

  Future<Paise> spend() async => (await engine.monthSummary(2026, 12)).spend;

  test('a share above the payment adds the rest as cash', () async {
    final txn = await dinner();
    await split(txn);
    final paid = (await ledger()).singleWhere((e) => e.id == txn);
    final part = (await cash()).single;
    expect(part.cashPartOf, txn);
    expect(part.amount, const Paise(10000));
    expect(part.direction, Direction.debit);
    expect(part.ledgerClass, LedgerClass.spend);
    expect(part.occurredAt, paid.occurredAt);
    expect(part.counterparty, paid.counterparty);
    expect(part.category, paid.category);
    // The bank payment keeps its amount and counts in full.
    expect(paid.amount, const Paise(50000));
    expect(paid.paidAmount, const Paise(50000));
    expect(await spend(), const Paise(60000));
    final month = await engine.periodSummary(
      DateTime.utc(2026, 12),
      DateTime.utc(2027),
    );
    expect(month.spend, const Paise(60000));
    expect(month.byCategory.values.single, const Paise(60000));
  });

  test(
    'Top spends counts the cash part in the sum, not as a payment',
    () async {
      final txn = await dinner();
      await split(txn);
      final top = (await engine.topSpends(
        DateTime.utc(2026, 12),
        DateTime.utc(2027),
      )).single;
      expect(top.total, const Paise(60000));
      expect(top.count, 1);
      expect(top.latestTxnId, txn);
    },
  );

  test('a cash part with no payee says what it is', () async {
    await engine.ingest([
      smsOf('Rs 500.00 debited from A/c XX1234 on 05-Dec-26.', day),
    ]);
    final paid = (await ledger()).single;
    expect(paid.counterparty, isNull);
    await split(paid.id);
    expect((await cash()).single.payeeLabel.kind, PayeeLabelKind.cashPart);
  });

  test('a scanned payment gives its cash part the name of the scan', () async {
    await engine.ingest([
      smsOf('Rs 500.00 debited from A/c XX1234 on 05-Dec-26.', day),
    ]);
    final paid = (await ledger()).single;
    await engine.database
        .into(engine.database.scanIntents)
        .insert(
          ScanIntentsCompanion.insert(
            pa: 'sampleshop@upi',
            pn: const Value('Sample Shop'),
            amountPaise: const Value(50000),
            scannedAt: day,
            matchedTxnId: Value(paid.id),
          ),
        );
    await split(paid.id);
    final part = (await cash()).single;
    expect(part.counterparty, 'Sample Shop');
    expect(part.upiId, 'sampleshop@upi');
  });

  test('the same share again, or a reclassify, adds no second one', () async {
    final txn = await dinner();
    await split(txn);
    final id = (await cash()).single.id;
    await split(txn);
    await engine.reclassify();
    expect((await cash()).single.id, id);
  });

  test('it follows the share, and goes with the split', () async {
    final txn = await dinner();
    await split(txn);
    final id = (await cash()).single.id;
    await split(txn, share: 700);
    expect((await cash()).single.id, id);
    expect((await cash()).single.amount, const Paise(20000));
    await split(txn, share: 500);
    expect(await cash(), isEmpty);
    await split(txn);
    await engine.clearSplitShare(txn);
    expect(await cash(), isEmpty);
    expect(await spend(), const Paise(50000));
  });

  test('it follows the category, picked on either of the two', () async {
    final txn = await dinner();
    await split(txn);
    await engine.setCategory(txn, 'travel');
    expect((await cash()).single.category, 'travel');
    await engine.setCategory((await cash()).single.id, 'health');
    expect({for (final e in await ledger()) e.category}, {'health'});
    await engine.clearCategory((await cash()).single.id);
    expect({for (final e in await ledger()) e.category}, hasLength(1));
    expect((await cash()).single.category, isNot('health'));
  });

  test('deleted, it stays gone until the share changes', () async {
    final txn = await dinner();
    await split(txn);
    expect(
      await engine.deleteManualEntry((await cash()).single.id),
      DeleteEntryResult.deleted,
    );
    await split(txn);
    await engine.reclassify();
    expect(await cash(), isEmpty);
    await split(txn, share: 700);
    expect((await cash()).single.amount, const Paise(20000));
    // And the first share again is a change too.
    await split(txn);
    expect((await cash()).single.amount, const Paise(10000));
  });

  test('a payment that does not count has no cash part', () async {
    final txn = await dinner();
    await split(txn);
    await engine.setExcluded(txn, excluded: true);
    expect(await cash(), isEmpty);
    expect(await spend(), const Paise(0));
    await engine.setExcluded(txn, excluded: false);
    expect(await cash(), hasLength(1));
  });

  test('it goes when its payment does', () async {
    await engine.ingestEmails([
      emailOf(
        body: 'Rs 500.00 debited from A/c XX1234 to BARBEQUE NATION.',
        at: day,
      ),
    ]);
    await split((await ledger()).single.id);
    expect(await cash(), hasLength(1));
    await engine.deleteEmailOnlyTransactions();
    expect(await ledger(), isEmpty);
  });

  test('it cannot be split, settled or linked with other payments', () async {
    final txn = await dinner();
    await split(txn);
    final id = (await cash()).single.id;
    await expectLater(split(id), throwsArgumentError);
    await expectLater(
      engine.setSettlementLink(
        id,
        settlementId: 'x',
        settled: const Paise(100),
      ),
      throwsArgumentError,
    );
  });

  test('it raises no alert and no question', () async {
    final txn = await dinner();
    await split(txn);
    DateTime now() => day.add(const Duration(hours: 1));
    final plan = await engine.alertPlan(now: now);
    expect([for (final p in plan.show) p.entry.id], [txn]);
    final questions = await engine.watchCategoryQuestions(now: now).first;
    final id = (await cash()).single.id;
    for (final q in questions) {
      expect(q.txnIds, isNot(contains(id)));
    }
  });

  test('it is no account movement and no monthly payment', () async {
    for (var month = 9; month <= 11; month++) {
      await engine.ingest([
        smsOf(
          'Rs 500.00 debited from A/c XX1234 to GYM CLUB. UPI Reference '
          'number 6345000000$month. Avl bal Rs ${20000 - month * 500}.00',
          DateTime.utc(2026, month, 5, 6),
        ),
      ]);
    }
    final gaps = await engine.balanceGaps(now: day);
    for (final (i, e) in (await ledger()).indexed) {
      await engine.setSplitShare(
        e.id,
        splitId: 's$i',
        myShare: const Paise(60000),
        splitAmount: const Paise(80000),
      );
    }
    expect(await cash(), hasLength(3));
    expect((await engine.balanceGaps(now: day)).length, gaps.length);
    final monthly = await engine.recurring(nowUtc: day);
    expect(monthly.single.amount, const Paise(50000));
  });

  test('new messages classify beside it without a full run', () async {
    await engine.close();
    engine = await openTestEngine(fullClassifyDelay: const Duration(hours: 1));
    final txn = await dinner();
    await split(txn);
    await engine.setCategory(txn, 'travel');
    final id = (await cash()).single.id;
    await engine.ingest([
      smsOf(
        'Rs 100.00 debited from A/c XX1234 to BARBEQUE NATION. UPI Reference '
        'number 634533333333',
        day.add(const Duration(minutes: 1)),
      ),
    ]);
    expect((await cash()).single.id, id);
    expect((await cash()).single.category, 'travel');
    expect(await ledger(), hasLength(3));
  });

  test('a payment with no category asks about itself only', () async {
    await engine.ingest([
      smsOf(
        'Rs 500.00 debited from A/c XX1234 to ZXQW. UPI Reference number '
        '634544444444',
        day,
      ),
    ]);
    final txn = (await ledger()).single.id;
    await split(txn);
    final questions = await engine
        .watchCategoryQuestions(now: () => day.add(const Duration(days: 2)))
        .first;
    expect([for (final q in questions) ...q.txnIds], [txn]);
  });

  test('a message or a statement row never joins it', () async {
    final txn = await dinner();
    await split(txn);
    await engine.ingest([
      smsOf(
        'Rs 100.00 debited from A/c XX1234 to BARBEQUE NATION. UPI Reference '
        'number 634522222222',
        day.add(const Duration(minutes: 1)),
      ),
    ]);
    expect(await ledger(), hasLength(3));
    final preview = await engine.previewStatement(
      StatementReading(
        bankId: 'hdfc',
        accountLast4: null,
        from: day,
        to: day,
        rows: [
          StatementRow(
            day: DateTime.utc(2026, 12, 5),
            amount: const Paise(10000),
            direction: Direction.debit,
            balance: const Paise(0),
            payee: null,
            reference: null,
            positionInDay: 0,
          ),
          StatementRow(
            day: DateTime.utc(2026, 12, 5),
            amount: const Paise(10000),
            direction: Direction.debit,
            balance: const Paise(0),
            payee: null,
            reference: null,
            positionInDay: 1,
          ),
        ],
        unreadable: 0,
      ),
      bank: 'HDFC',
      accountLast4: null,
    );
    // The bank's own ₹100 is there; the cash ₹100 is not one of them.
    expect((preview.alreadyInFincy, preview.toAdd), (1, 1));
  });

  test('a split stored by an older version gets its entry, once', () async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    Future<FincyEngine> open() => FincyEngine.open(
      executor: NativeDatabase(File('${dir.path}/db')),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
    await engine.close();
    engine = await open();
    final txn = await dinner();
    // As the older version left it: the share, and no cash entry.
    await engine.database.customStatement(
      'INSERT INTO user_decisions (txn_id, kind, value, decided_at) '
      "VALUES ($txn, 'splitShare', '60000/80000:s1', 0)",
    );
    await engine.database.customStatement(
      "DELETE FROM cursors WHERE name = 'cashPartsAdded'",
    );
    for (var run = 0; run < 2; run++) {
      await engine.close();
      engine = await open();
      await engine.monthSummary(2026, 12);
      expect(await cash(), hasLength(1), reason: 'open $run');
    }
  });
}
