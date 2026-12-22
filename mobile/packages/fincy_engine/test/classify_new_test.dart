import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart'
    show TableUpdateQuery, Value, driftRuntimeOptions;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/pipeline/classify_new.dart'
    show fastTierMaxRows;
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Decision #134: new rows get a per-row classify at once, the full classify
/// follows later, and the fast tier stores what a full classify would.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final at = DateTime.utc(2026, 12, 5, 10);
  var ref = 400000000000;
  var inbox = 0;

  String debit(int rupees, String to, {int? reference, String acct = '1111'}) =>
      'Sent Rs.$rupees.00\nFrom HDFC Bank A/C *$acct\nTo $to\n'
      'On 05/12/26\nRef ${reference ?? ++ref}\nNot You?\n'
      'Call 18002586161/SMS BLOCK UPI to 7308080808';
  String credit(int rupees, String from, {int? reference}) =>
      'Rs.$rupees.00 credited to HDFC Bank A/c XX2222 on 05-12-26 '
      'from VPA $from (UPI ${reference ?? ++ref})';
  IncomingSms sms(String body, DateTime when, {String sender = 'AD-HDFCBK'}) =>
      IncomingSms(
        sender: sender,
        body: RawText(body),
        receivedAt: when,
        inboxId: ++inbox,
      );

  late FincyEngine engine;

  Future<void> open({Duration delay = const Duration(hours: 1)}) async {
    engine = await openTestEngine(fullClassifyDelay: delay);
    // A ledger that is already classified, as after an open.
    await engine.ingest([
      sms(debit(120, 'OLD SHOP A'), at.subtract(const Duration(days: 3))),
      sms(debit(130, 'OLD SHOP B'), at.subtract(const Duration(days: 2))),
      sms(credit(900, 'friend@okicici'), at.subtract(const Duration(days: 1))),
    ]);
    await engine.reclassify();
    engine.fastClassifyRuns = 0;
  }

  setUp(open);
  tearDown(() => engine.close());

  test('channels are read for the given rows only', () async {
    final all = await engine.database.channelsByTxn();
    expect(all.keys, hasLength(3));
    final first = all.keys.first;
    final one = await engine.database.channelsByTxn([first]);
    expect(one, {first: all[first]});
    expect(await engine.database.channelsByTxn(const []), isEmpty);
  });

  Future<Map<int, ClassRow>> classes() async => {
    for (final c
        in await engine.database
            .select(engine.database.txnClassification)
            .get())
      c.txnId: c,
  };

  /// What the fast tier stored, then what a full classify stores: equal.
  Future<Map<int, ClassRow>> expectSameAsFull() async {
    final fast = await classes();
    await engine.reclassify();
    expect(await classes(), fast);
    return fast;
  }

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  test('a new merchant payment is classified by the fast tier', () async {
    final fullRuns = engine.classifyRuns;
    await engine.ingest([sms(debit(499, 'SWIGGY'), at)]);

    expect(engine.fastClassifyRuns, 1);
    expect(engine.classifyRuns, fullRuns);
    final row = (await ledger()).singleWhere((e) => e.amount.value == 49900);
    expect(row.ledgerClass, LedgerClass.spend);
    expect(row.categorySource, CategorySource.merchant);
    await expectSameAsFull();
  });

  test('credits from a payee do not make it seen: the new-payee pattern '
      'agrees in both tiers', () async {
    final db = engine.database;
    const rule = PatternRule(
      weekdays: {1, 2, 3, 4, 5, 6, 7},
      startHour: 0,
      endHour: 24,
      minPaise: 0,
      maxPaise: 100000000,
      scope: PayeeScope.newPayees,
    );
    await db
        .into(db.patternCandidates)
        .insert(
          PatternCandidatesCompanion.insert(
            id: 'rides-test',
            kind: 'rides',
            category: const Value('transport'),
            status: 'confirmed',
            evidence: 9,
            factsJson: '{}',
            ruleJson: Value(jsonEncode(rule.toJson())),
            updatedAt: at,
          ),
        );
    await engine.ingest([
      for (var d = 0; d < 3; d++)
        sms(
          credit(100 + d * 37, 'payer@okicici'),
          at.subtract(Duration(days: 20 * (d + 1))),
        ),
    ]);
    await engine.reclassify();
    await engine.ingest([sms(debit(150, 'payer@okicici'), at)]);

    final row = (await ledger()).singleWhere((e) => e.amount.value == 15000);
    expect(
      (row.category, row.categorySource),
      ('transport', CategorySource.pattern),
    );
    await expectSameAsFull();
  });

  test(
    'a UPI-only payer the user sorted is learned by the fast tier',
    () async {
      await engine.ingest([sms(credit(300, 'who@okicici'), at)]);
      await engine.reclassify();
      final first = (await ledger()).singleWhere(
        (e) => e.amount.value == 30000,
      );
      await engine.setCategory(first.id, 'salary');
      final fullRuns = engine.classifyRuns;
      await engine.ingest([
        sms(credit(310, 'who@okicici'), at.add(const Duration(days: 30))),
      ]);
      final row = (await ledger()).singleWhere((e) => e.amount.value == 31000);
      expect(
        (row.category, row.categorySource),
        ('salary', CategorySource.learned),
      );
      expect(engine.classifyRuns, fullRuns);
      await expectSameAsFull();
    },
  );

  test('a payee rule applies to a new row in the fast tier', () async {
    await engine.upsertRule('KIOSK', 'snacks');
    final fullRuns = engine.classifyRuns;
    await engine.ingest([sms(debit(40, 'KIOSK'), at)]);

    expect(engine.classifyRuns, fullRuns);
    final row = (await ledger()).singleWhere((e) => e.amount.value == 4000);
    expect(
      (row.category, row.categorySource),
      ('snacks', CategorySource.userRule),
    );
    await expectSameAsFull();
  });

  test('a new credit pairs with a debit of the same amount within 30 min: '
      'both are transfer after the fast tier', () async {
    await engine.ingest([sms(debit(500, 'ODDITY'), at)]);
    await engine.reclassify();
    final fullRuns = engine.classifyRuns;

    await engine.ingest([
      sms(credit(500, 'self@okicici'), at.add(const Duration(minutes: 10))),
    ]);

    expect(engine.classifyRuns, fullRuns);
    final rows = (await ledger()).where((e) => e.amount.value == 50000);
    expect(rows, hasLength(2));
    expect(rows.every((e) => e.ledgerClass == LedgerClass.transfer), isTrue);
    await expectSameAsFull();
  });

  group('a card-bill receipt and its bank debit (#11)', () {
    IncomingSms receipt(int rupees, DateTime when) => sms(
      'DEAR HDFCBANK CARDMEMBER, PAYMENT OF Rs. $rupees.00 RECEIVED TOWARDS '
      'YOUR CREDIT CARD ENDING WITH 6908 ON 5-12-2026.YOUR AVAILABLE LIMIT IS '
      'RS. 48000.00',
      when,
    );

    Future<List<LedgerClass>> classes(int rupees) async => [
      for (final e in await ledger())
        if (e.amount.value == rupees * 100) e.ledgerClass,
    ];

    test(
      'the receipt second: the older debit stops counting as spend',
      () async {
        await engine.ingest([sms(debit(1853, 'XYZ PAYMENTS'), at)]);
        await engine.reclassify();
        expect(await classes(1853), [LedgerClass.spend]);
        await engine.ingest([receipt(1853, at.add(const Duration(days: 2)))]);
        expect(await classes(1853), everyElement(LedgerClass.transfer));
        await expectSameAsFull();
      },
    );

    test('the debit second, and a later payment of that amount', () async {
      await engine.ingest([receipt(1853, at)]);
      await engine.reclassify();
      await engine.ingest([
        sms(debit(1853, 'XYZ PAYMENTS'), at.add(const Duration(minutes: 50))),
      ]);
      expect(await classes(1853), everyElement(LedgerClass.transfer));
      await expectSameAsFull();
      // Another payment of the same amount is not the bill, and reading it
      // leaves the bill alone.
      await engine.ingest([
        sms(debit(1853, 'TV SHOP'), at.add(const Duration(minutes: 55))),
      ]);
      expect(
        (await classes(1853)).where((c) => c == LedgerClass.spend),
        hasLength(1),
      );
      await expectSameAsFull();
    });
  });

  test('a better pair keeps the older pair apart (closure is exact)', () async {
    // D0 and C pair (gap 1 min). A new debit D1 is farther from C, so the
    // full pass leaves D1 alone; the fast tier must agree.
    await engine.ingest([
      sms(debit(700, 'ODD ONE'), at),
      sms(credit(700, 'self@okicici'), at.add(const Duration(minutes: 1))),
    ]);
    await engine.reclassify();

    await engine.ingest([
      sms(debit(700, 'ODD TWO'), at.add(const Duration(minutes: 20))),
    ]);

    final rows = await ledger();
    final newest = rows.singleWhere(
      (e) => e.occurredAt == at.add(const Duration(minutes: 20)),
    );
    expect(newest.ledgerClass, LedgerClass.spend);
    await expectSameAsFull();
  });

  test('a shared reference pairs a new row with an older one at any '
      'distance', () async {
    await engine.ingest([sms(debit(640, 'ODDITY', reference: 555000111), at)]);
    await engine.reclassify();

    await engine.ingest([
      sms(
        credit(640, 'self@okicici', reference: 555000111),
        at.add(const Duration(hours: 5)),
      ),
    ]);

    final rows = (await ledger()).where((e) => e.amount.value == 64000);
    expect(rows.every((e) => e.ledgerClass == LedgerClass.transfer), isTrue);
    await expectSameAsFull();
  });

  test('a user decision on the older leg is kept', () async {
    await engine.ingest([sms(debit(500, 'ODDITY'), at)]);
    await engine.reclassify();
    final debitId = (await ledger())
        .singleWhere((e) => e.amount.value == 50000)
        .id;
    await engine.setTransfer(debitId, isTransfer: false);

    await engine.ingest([
      sms(credit(500, 'self@okicici'), at.add(const Duration(minutes: 5))),
    ]);

    final rows = (await ledger()).where((e) => e.amount.value == 50000);
    expect(rows.any((e) => e.ledgerClass == LedgerClass.transfer), isFalse);
    await expectSameAsFull();
  });

  test('an old row keeps its group mark when a new row joins its pair '
      'component', () async {
    await engine.ingest([
      sms(debit(100, 'rahul@okicici'), at),
      sms(credit(80, 'rahul@okicici'), at.add(const Duration(hours: 1))),
    ]);
    await engine.reclassify();
    final group = await engine.database
        .select(engine.database.txnGroups)
        .getSingle();
    await engine.clubGroup(group.id);
    final clubbed = {
      for (final c in (await classes()).values)
        if (c.groupId != null) c.txnId: c,
    };
    expect(clubbed, hasLength(2));

    await engine.ingest([
      sms(debit(100, 'ODDITY'), at.add(const Duration(minutes: 10))),
    ]);

    final after = await classes();
    for (final c in clubbed.values) {
      expect(after[c.txnId], c);
    }
  });

  test('a new credit from a payee with stored spends is not counted as '
      'spend', () async {
    await engine.ingest([
      sms(debit(60, 'someone@ybl'), at),
      sms(debit(61, 'someone@ybl'), at.add(const Duration(days: 1))),
    ]);
    await engine.reclassify();

    await engine.ingest([
      sms(credit(62, 'someone@ybl'), at.add(const Duration(days: 9))),
    ]);

    final row = (await ledger()).singleWhere((e) => e.amount.value == 6200);
    expect(row.ledgerClass, LedgerClass.income);
  });

  test('a generic-template read is unsure after the fast tier', () async {
    await engine.ingest([
      sms('Rs 75.00 debited from A/c XX1111 towards ODDITY', at),
    ]);

    final row = (await ledger()).singleWhere((e) => e.amount.value == 7500);
    expect(engine.fastClassifyRuns, 1);
    expect(row.unsure, isTrue);
    await expectSameAsFull();
  });

  test('an ambiguous email is unsure after the fast tier', () async {
    String card(int m) =>
        'Rs.499 spent on HDFC Bank Card x1234 at SWIGGY on 2026-12-08:'
        '15:${(30 + m).toString().padLeft(2, '0')}:00.';
    final t = DateTime.utc(2026, 12, 8, 10);
    await engine.ingest([
      smsOf(card(0), t),
      smsOf(card(5), t.add(const Duration(minutes: 5))),
    ]);
    await engine.reclassify();

    await engine.ingestEmails([
      emailOf(
        body:
            'Rs.499.00 is debited from your HDFC Bank Credit Card ending 1234 '
            'towards SWIGGY on 08 Dec, 2026 at 15:30:00.',
        at: t.add(const Duration(minutes: 20)),
      ),
    ]);

    expect((await ledger()).where((e) => e.unsure), hasLength(1));
    await expectSameAsFull();
  });

  test('a scan matches a new payment in the fast tier', () async {
    final db = engine.database;
    await db
        .into(db.scanIntents)
        .insert(
          ScanIntentsCompanion.insert(
            pa: 'shop@okicici',
            pn: const Value('SHOP'),
            mc: const Value('5411'),
            scannedAt: DateTime.now().toUtc(),
          ),
        );
    final now = DateTime.now().toUtc();
    await engine.ingest([sms(debit(80, 'shop@okicici'), now)]);

    final row = (await ledger()).singleWhere((e) => e.amount.value == 8000);
    expect(row.categorySource, CategorySource.scan);
    final scan = await db.select(db.scanIntents).getSingle();
    expect(scan.matchedTxnId, row.id);
    // A later fast tier keeps the recorded match.
    await engine.ingest([sms(debit(81, 'shop@okicici'), now)]);
    expect(
      (await ledger()).singleWhere((e) => e.id == row.id).categorySource,
      CategorySource.scan,
    );
    await expectSameAsFull();
  });

  test('a scan that matches nothing or is too old stays open', () async {
    final db = engine.database;
    await db
        .into(db.scanIntents)
        .insert(
          ScanIntentsCompanion.insert(
            pa: 'else@okicici',
            scannedAt: DateTime.now().toUtc().subtract(
              const Duration(days: 200),
            ),
          ),
        );
    await engine.ingest([sms(debit(55, 'OTHER'), at)]);
    expect((await db.select(db.scanIntents).getSingle()).matchedTxnId, isNull);
  });

  test('a new payee is counted with the stored spend of that payee', () async {
    await engine.ingest([
      sms(debit(60, 'someone@ybl'), at),
      sms(debit(61, 'someone@ybl'), at.add(const Duration(days: 1))),
    ]);
    await engine.reclassify();

    await engine.ingest([
      sms(debit(62, 'someone@ybl'), at.add(const Duration(days: 2))),
    ]);

    await expectSameAsFull();
  });

  test('the ledger is settled right after the fast tier', () async {
    await engine.ingest([sms(debit(499, 'SWIGGY'), at)]);

    expect(await engine.isSettled(), isTrue);
    expect(await engine.database.hasUnclassified(), isFalse);
  });

  test('the fast tier does not touch patterns, groups or the cursor', () async {
    final before = await engine.database.cursor(classifiedAt);
    var writes = 0;
    final sub = engine.database
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            engine.database.patternCandidates,
            engine.database.txnGroups,
          ]),
        )
        .listen((_) => writes++);

    await engine.ingest([sms(debit(499, 'SWIGGY'), at)]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();

    expect(writes, 0);
    expect(await engine.database.cursor(classifiedAt), before);
  });

  test('the full tier runs after the delay, coalesced', () async {
    await engine.close();
    await open(delay: const Duration(milliseconds: 700));
    final fullRuns = engine.classifyRuns;

    await engine.ingest([sms(debit(21, 'SHOP ONE'), at)]);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    await engine.ingest([sms(debit(22, 'SHOP TWO'), at)]);
    expect(engine.classifyRuns, fullRuns);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    // The second fast tier restarted the delay.
    expect(engine.classifyRuns, fullRuns);
    await Future<void>.delayed(const Duration(milliseconds: 1200));

    expect(engine.fastClassifyRuns, 2);
    expect(engine.classifyRuns, fullRuns + 1);
  });

  test('flushClassify runs the pending full classify at once', () async {
    await engine.flushClassify();
    final fullRuns = engine.classifyRuns;
    await engine.ingest([sms(debit(21, 'SHOP ONE'), at)]);
    expect(engine.classifyRuns, fullRuns);

    await engine.flushClassify();

    expect(engine.classifyRuns, fullRuns + 1);
    // Nothing pending now.
    await engine.flushClassify();
    expect(engine.classifyRuns, fullRuns + 1);
  });

  test('close cancels a pending full classify', () async {
    await engine.close();
    await open(delay: const Duration(milliseconds: 100));
    await engine.ingest([sms(debit(21, 'SHOP ONE'), at)]);
    final fullRuns = engine.classifyRuns;

    await engine.close();
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(engine.classifyRuns, fullRuns);
    // tearDown closes again: a second close is harmless here.
    engine = await openTestEngine();
  });

  group('paths that need a full classify run it directly', () {
    test('reclassify, setUserName and a rule change', () async {
      final runs = engine.classifyRuns;
      await engine.reclassify();
      await engine.setUserName('Asha Rao');
      await engine.upsertRule('KIOSK', 'snacks');
      await engine.removeRule('KIOSK');
      expect(engine.classifyRuns, runs + 4);
      expect(engine.fastClassifyRuns, 0);
    });

    test('an event with no transaction classifies in full', () async {
      final fullRuns = engine.classifyRuns;
      final unknown = loadFixtures().firstWhere(
        (f) => f['name'] == 'hdfc_refund_for_failed',
      );
      await engine.ingest([smsFromFixture(unknown)]);

      expect(engine.fastClassifyRuns, 0);
      expect(engine.classifyRuns, fullRuns + 1);
    });

    test('too many rows to pair with fall back to a full classify', () async {
      final db = engine.database;
      await db.batch(
        (b) => b.insertAll(db.transactions, [
          for (var i = 0; i <= fastTierMaxRows; i++)
            TransactionsCompanion.insert(
              amountPaise: 33300,
              direction: 'debit',
              ledgerClass: 'spend',
              occurredAt: at.add(Duration(seconds: i)),
              bank: 'HDFC',
              accountLast4: const Value('1111'),
              counterparty: Value('BULK $i'),
              method: 'upi',
            ),
        ]),
      );
      await engine.reclassify();
      final fullRuns = engine.classifyRuns;

      await engine.ingest([sms(debit(333, 'BULK NEW'), at)]);

      expect(engine.fastClassifyRuns, 1);
      expect(engine.classifyRuns, fullRuns + 1);
      expect(await db.hasUnclassified(), isFalse);
    });

    test('a failed fast tier stays dirty and the full one runs next', () async {
      final db = engine.database;
      // A broken row the new payment could pair with.
      final bad = await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: 12300,
              direction: 'sideways',
              ledgerClass: 'spend',
              occurredAt: at,
              bank: 'HDFC',
              method: 'upi',
            ),
          );
      await expectLater(
        engine.ingest([sms(debit(123, 'SHOP'), at)]),
        throwsA(isA<ArgumentError>()),
      );
      await (db.delete(db.transactions)..where((t) => t.id.equals(bad))).go();

      final fullRuns = engine.classifyRuns;
      await engine.classifyIfDirty();

      expect(engine.classifyRuns, fullRuns + 1);
      expect(await db.hasUnclassified(), isFalse);
    });
  });

  test(
    'the end of an external run classifies in full, not in the fast tier',
    () async {
      final fullRuns = engine.classifyRuns;
      engine.beginExternalRun();
      // Rows the run wrote and left for its end, as Gmail does.
      await engine.ingestEmails([
        emailFromFixture(loadEmailFixtures().first),
      ], classify: false);
      await engine.endExternalRun();

      expect(engine.fastClassifyRuns, 0);
      expect(engine.classifyRuns, greaterThan(fullRuns));
      expect(await engine.isSettled(), isTrue);
    },
  );

  test('closing during a fast tier arms no full classify afterwards', () async {
    await engine.ingestNotifications(const [], classify: false);
    await engine.ingest([sms(debit(311, 'NEWSHOP'), at)]);
    final runs = engine.classifyRuns;
    final going = engine.ingest([sms(debit(312, 'NEWSHOP2'), at)]);
    await going;
    await engine.close();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(engine.classifyRuns, runs);
  });
}
