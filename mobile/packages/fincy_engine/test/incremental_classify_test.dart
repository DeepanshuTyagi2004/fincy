import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart'
    show TableUpdateQuery, Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/pipeline/classify_all.dart'
    show groupSuggested;
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

/// Decision #125: classify only when something changed, write only what
/// differs, and give the same result as one full classify.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  group('equals a full classify', () {
    for (final seed in [1, 2, 3, 4, 5]) {
      test('random ledger, seed $seed', () => _propertyRun(seed));
    }
  });

  group('nothing new', () {
    late FincyEngine engine;
    final at = DateTime.utc(2026, 12, 5, 10);
    late FakeArchive inbox;
    final ledgerEmits = <int>[];
    final settled = <bool>[];
    final subs = <StreamSubscription<Object?>>[];

    IncomingSms sms(String body, int id, {int minute = 0}) => IncomingSms(
      sender: 'AD-HDFCBK',
      body: RawText(body),
      receivedAt: at.add(Duration(minutes: minute)),
      inboxId: id,
    );

    Future<void> quiet() =>
        Future<void>.delayed(const Duration(milliseconds: 150));

    setUp(() async {
      ledgerEmits.clear();
      settled.clear();
      engine = await openTestEngine();
      inbox = FakeArchive([
        (id: 2, sms: sms('Rs 100.00 debited from A/c XX1111 towards SHOP', 2)),
        (
          id: 1,
          sms: sms(
            'Rs 100.00 debited from A/c XX1111 towards KIOSK',
            1,
            minute: 5,
          ),
        ),
      ]);
      await engine.catchUp(inbox).drain<void>();
      subs
        ..add(engine.watchLedger().listen((l) => ledgerEmits.add(l.length)))
        ..add(engine.watchSettled().listen(settled.add));
      await quiet();
    });
    tearDown(() async {
      for (final s in subs) {
        await s.cancel();
      }
      subs.clear();
      await engine.close();
    });

    test('a catch-up that finds nothing does not classify or ping', () async {
      final runs = engine.classifyRuns;
      final emits = ledgerEmits.length;
      final seen = settled.length;
      await engine.catchUp(inbox).drain<void>();
      await engine.catchUp(FakeArchive([])).drain<void>();
      await quiet();
      expect(engine.classifyRuns, runs);
      expect(ledgerEmits, hasLength(emits));
      expect(settled, hasLength(seen));
    });

    test('a catch-up that reads a new message holds, then settles', () async {
      final runs = engine.classifyRuns;
      final seen = settled.length;
      inbox.rows.add((
        id: 3,
        sms: sms(
          'Rs 55.00 debited from A/c XX1111 towards NEWCO',
          3,
          minute: 9,
        ),
      ));
      await engine.catchUp(inbox).drain<void>();
      await quiet();
      expect(engine.classifyRuns, runs + 1);
      expect(settled.sublist(seen), [false, true]);
      expect(ledgerEmits.last, 3);
    });

    test(
      'email and notification ingests that add nothing stay quiet',
      () async {
        final mail = emailOf(
          body: 'Rs 500.00 debited from your account XX1234',
          from: 'news@shop.example',
          at: at,
        );
        final note = notificationOf(
          package: 'com.unknown.app',
          text: 'Paid Rs 5',
          at: at,
        );
        final runs = engine.classifyRuns;
        final emits = ledgerEmits.length;
        final seen = settled.length;
        await engine.ingestEmails([]);
        await engine.ingestEmails([mail]);
        await engine.ingestNotifications([]);
        await engine.ingestNotifications([note]);
        await engine.ingest([
          sms('Rs 100.00 debited from A/c XX1111 towards SHOP', 2),
        ]);
        await quiet();
        expect(engine.classifyRuns, runs);
        expect(ledgerEmits, hasLength(emits));
        expect(settled, hasLength(seen));
      },
    );

    test('a duplicate email adds nothing after the first', () async {
      final fixture = loadEmailFixtures().firstWhere(
        (f) => f['name'] == 'hdfc_email_upi_debit_old_2',
      );
      final runs = engine.classifyRuns;
      await engine.ingestEmails([emailFromFixture(fixture)]);
      expect(engine.classifyRuns, runs + 1);
      await engine.ingestEmails([emailFromFixture(fixture)]);
      expect(engine.classifyRuns, runs + 1);
    });

    test('an unchanged forced classify writes no row', () async {
      final writes = <Object?>[];
      final sub = engine.database
          .tableUpdates(
            TableUpdateQuery.onAllTables([
              engine.database.txnClassification,
              engine.database.patternCandidates,
              engine.database.txnGroups,
              engine.database.scanIntents,
            ]),
          )
          .listen(writes.add);
      await engine.reclassify();
      await quiet();
      await sub.cancel();
      expect(writes, isEmpty);
    });

    test('a rescan always classifies and holds from its start', () async {
      final runs = engine.classifyRuns;
      final seen = settled.length;
      await engine.rescan(inbox).drain<void>();
      await quiet();
      expect(engine.classifyRuns, runs + 1);
      expect(settled.sublist(seen), [false, true]);
    });
  });

  group('a full classify lost with its process', () {
    final at = DateTime.utc(2026, 12, 5, 10);
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('fincy_pending'));
    tearDown(() => dir.deleteSync(recursive: true));

    Future<FincyEngine> open() => FincyEngine.open(
      executor: NativeDatabase(File('${dir.path}/db.sqlite')),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
      fullClassifyDelay: const Duration(hours: 1),
    );

    test('runs once at the next flush, and not again', () async {
      var engine = await open();
      // Nothing is pending on a new ledger.
      await engine.flushClassify();
      expect(engine.classifyRuns, 0);
      await engine.ingest([
        smsOf('Rs 1.00 debited from A/c XX1111 towards A', at),
      ]);
      expect(engine.fastClassifyRuns, 1);
      // The process ends before the delayed full classify.
      await engine.close();

      engine = await open();
      await engine.flushClassify();
      expect(engine.classifyRuns, 1);
      await engine.flushClassify();
      expect(engine.classifyRuns, 1);
      await engine.close();

      engine = await open();
      await engine.flushClassify();
      expect(engine.classifyRuns, 0);
      await engine.close();
    });
  });

  group('classifyIfDirty and coalescing', () {
    late FincyEngine engine;
    final at = DateTime.utc(2026, 12, 5, 10);

    setUp(() async {
      engine = await openTestEngine();
      // Warm up, so the first-read check is behind us.
      await engine.ingest([
        smsOf('Rs 1.00 debited from A/c XX1111 towards A', at),
      ]);
    });
    tearDown(() => engine.close());

    IncomingSms pay(int n) => smsOf(
      'Rs ${10 + n}.00 debited from A/c XX1111 towards SHOP$n',
      at.add(Duration(hours: n)),
    );

    test('three overlapping ingests classify once', () async {
      final runs = engine.classifyRuns;
      await Future.wait([
        engine.ingest([pay(1)]),
        engine.ingest([pay(2)]),
        engine.ingest([pay(3)]),
      ]);
      expect(engine.classifyRuns, runs + 1);
      expect(await engine.watchLedger().first, hasLength(4));
      // Every row is classified when the calls return.
      expect(await engine.isSettled(), isTrue);
    });

    test(
      'a read without classify leaves the work to classifyIfDirty',
      () async {
        final runs = engine.classifyRuns;
        await engine.ingestNotifications([
          notificationOf(
            text: 'Paid Rs 20.00 to SHOP via UPI',
            at: at.add(const Duration(hours: 5)),
          ),
        ], classify: false);
        await engine.ingestEmails([], classify: false);
        expect(engine.classifyRuns, runs);
        await engine.classifyIfDirty();
        await engine.classifyIfDirty();
        expect(engine.classifyRuns, runs + 1);
      },
    );

    test(
      'an ingest that waits for another read classifies after both',
      () async {
        final runs = engine.classifyRuns;
        await Future.wait([
          engine.ingestEmails([], classify: false),
          engine.ingest([pay(1)]),
        ]);
        expect(engine.classifyRuns, runs + 1);
      },
    );

    test('forced classifies that overlap run at most twice', () async {
      final runs = engine.classifyRuns;
      await Future.wait([
        engine.reclassify(),
        engine.reclassify(),
        engine.reclassify(),
        engine.classifyIfDirty(),
      ]);
      expect(engine.classifyRuns - runs, lessThanOrEqualTo(2));
      expect(engine.classifyRuns - runs, greaterThanOrEqualTo(1));
    });

    test('classifyIfDirty waits for a running classify', () async {
      final running = engine.reclassify();
      final queued = engine.reclassify();
      await engine.classifyIfDirty();
      await Future.wait([running, queued]);
      await engine.classifyIfDirty();
    });

    test('a classification row of a missing payment is removed', () async {
      final db = engine.database;
      await db
          .into(db.txnClassification)
          .insert(
            TxnClassificationCompanion.insert(
              txnId: const Value(999),
              ledgerClass: 'spend',
              category: 'other',
              categorySource: 'default',
              unsure: false,
            ),
          );
      await engine.reclassify();
      final ids = [
        for (final r in await db.select(db.txnClassification).get()) r.txnId,
      ];
      expect(ids, isNot(contains(999)));
      expect(ids, hasLength(1));
    });

    test('a failed classify stays dirty and is tried again', () async {
      final db = engine.database;
      final bad = await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: 100,
              direction: 'sideways',
              ledgerClass: 'spend',
              occurredAt: at,
              bank: 'HDFC',
              method: 'upi',
            ),
          );
      await expectLater(engine.ingest([pay(7)]), throwsA(isA<ArgumentError>()));
      await expectLater(
        engine.classifyIfDirty(),
        throwsA(isA<ArgumentError>()),
      );
      await (db.delete(db.transactions)..where((t) => t.id.equals(bad))).go();
      await engine.classifyIfDirty();
      expect(await db.hasUnclassified(), isFalse);
    });

    test('a failed reclassify waits for nobody else', () async {
      final db = engine.database;
      await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: 100,
              direction: 'sideways',
              ledgerClass: 'spend',
              occurredAt: at,
              bank: 'HDFC',
              method: 'upi',
              counterparty: const Value('X'),
            ),
          );
      final first = engine.reclassify();
      final second = engine.reclassify();
      await expectLater(first, throwsA(isA<ArgumentError>()));
      await expectLater(second, throwsA(isA<ArgumentError>()));
    });
  });
}

// ---------------------------------------------------------------------------

/// Random SMS in random batches; after every batch (and some user decisions)
/// the tables must equal a fresh engine's after one full classify.
Future<void> _propertyRun(int seed) async {
  final rnd = Random(seed);
  final engine = await openTestEngine();
  addTearDown(engine.close);
  await engine.setUserName('Asha Rao');
  final base = DateTime.now().toUtc().subtract(const Duration(days: 40));
  var inbox = 0;
  final all = <IncomingSms>[];

  IncomingSms msg(String body, DateTime at, {String sender = 'AD-HDFCBK'}) =>
      IncomingSms(
        sender: sender,
        body: RawText(body),
        receivedAt: at,
        inboxId: ++inbox,
      );

  const people = [
    'rahul.k@okicici',
    'priya.s@okhdfc',
    'anita.d@oksbi',
    'vikram@ybl',
  ];
  const shops = ['SWIGGY', 'ZOMATO', 'KIOSK', 'NETFLIX', 'UBER INDIA'];
  const amounts = [100, 250, 300, 500, 500, 1200, 4000];
  const gaps = <Duration>[
    Duration(minutes: 1),
    Duration(hours: 1),
    Duration(hours: 71, minutes: 59),
    Duration(hours: 72),
    Duration(hours: 72, minutes: 1),
    Duration(hours: 24),
  ];
  DateTime when() => base.add(
    Duration(minutes: rnd.nextInt(36 * 24 * 60), seconds: 7 + rnd.nextInt(40)),
  );
  var ref = 100000000000;
  String debit(int rupees, String to) =>
      'Sent Rs.$rupees.00\nFrom HDFC Bank A/C *1111\nTo $to\n'
      'On 05/12/26\nRef ${++ref}\nNot You?\n'
      'Call 18002586161/SMS BLOCK UPI to 7308080808';
  String credit(int rupees, String from) =>
      'Rs.$rupees.00 credited to HDFC Bank A/c XX2222 on 05-12-26 '
      'from VPA $from (UPI ${++ref})';

  for (var i = 0; i < 70; i++) {
    final at = when();
    final amount = amounts[rnd.nextInt(amounts.length)];
    switch (rnd.nextInt(7)) {
      case 0 || 1:
        all.add(msg(debit(amount, shops[rnd.nextInt(shops.length)]), at));
      case 2:
        all.add(msg(debit(amount, people[rnd.nextInt(people.length)]), at));
      case 3:
        all.add(msg(credit(amount, people[rnd.nextInt(people.length)]), at));
      case 4:
        // A transfer pair at a window edge.
        final gap = gaps[rnd.nextInt(gaps.length)];
        all
          ..add(msg(debit(amount, 'ODDITY$i'), at))
          ..add(msg(credit(amount, 'self$i@okicici'), at.add(gap)));
      case 5:
        // A chain with one person, both directions, gaps at the 72 h edge.
        final who = people[rnd.nextInt(people.length)];
        var t = at;
        for (var k = 0; k < 2 + rnd.nextInt(3); k++) {
          all.add(
            msg(k.isEven ? debit(amount + k, who) : credit(amount, who), t),
          );
          t = t.add(gaps[rnd.nextInt(gaps.length)]);
        }
      default:
        // A guess from a sender the bank list does not know.
        all.add(msg(debit(amount, 'MYSTERY$i'), at, sender: 'XY-NEWBNK'));
    }
  }

  all.shuffle(rnd);
  var sawReview = false;
  var sawGroup = false;
  var at = 0;
  while (at < all.length) {
    final take = min(1 + rnd.nextInt(25), all.length - at);
    await engine.ingest(all.sublist(at, at + take));
    at += take;
    await _expectSameAsFull(engine);

    // The user acts on a few rows.
    final entries = await engine.watchLedger().first;
    final ids = [for (final e in entries) e.id];
    if (ids.isNotEmpty) {
      final id = ids[rnd.nextInt(ids.length)];
      final credit =
          entries.firstWhere((e) => e.id == id).direction == Direction.credit;
      switch (rnd.nextInt(5)) {
        case 0:
          await engine.setCategory(id, credit ? 'refund' : 'food');
        case 1:
          await engine.setTransfer(id, isTransfer: rnd.nextBool());
        case 2:
          await engine.setExcluded(id, excluded: rnd.nextBool());
        case 3:
          await engine.confirmLooksRight(id);
        default:
          break;
      }
    }
    final suggestions = await engine.watchLinkSuggestions().first;
    if (suggestions.isNotEmpty) {
      sawGroup = true;
      final s = suggestions[rnd.nextInt(suggestions.length)];
      await (rnd.nextBool()
          ? engine.clubGroup(s.id)
          : engine.keepSeparate(s.id));
    }
    sawReview |= (await engine.watchLedger().first).any(
      (e) => e.ledgerClass == LedgerClass.needsReview,
    );
    await _expectSameAsFull(engine);
  }
  expect(sawReview, isTrue, reason: 'seed $seed made no needsReview row');
  expect(sawGroup, isTrue, reason: 'seed $seed made no linked group');
}

/// A fresh engine holding the same facts and user answers, classified once.
Future<void> _expectSameAsFull(FincyEngine live) async {
  await live.classifyIfDirty();
  final a = live.database;
  final fresh = await openTestEngine();
  try {
    await fresh.setUserName('Asha Rao');
    final b = fresh.database;
    final events = await a.select(a.sourceEvents).get();
    final txns = await a.select(a.transactions).get();
    final links = await a.select(a.txnEvents).get();
    final decisions = await a.select(a.userDecisions).get();
    final rules = await a.select(a.categoryRules).get();
    final answered = [
      for (final g in await a.select(a.txnGroups).get())
        if (g.status != groupSuggested) g,
    ];
    final answeredIds = {for (final g in answered) g.id};
    final members = [
      for (final m in await a.select(a.txnGroupMembers).get())
        if (answeredIds.contains(m.groupId)) m,
    ];
    await b.batch(
      (x) => x
        ..insertAll(b.sourceEvents, events)
        ..insertAll(b.transactions, txns)
        ..insertAll(b.txnEvents, links)
        ..insertAll(b.userDecisions, decisions)
        ..insertAll(b.categoryRules, rules)
        ..insertAll(b.txnGroups, answered)
        ..insertAll(b.txnGroupMembers, members),
    );
    await fresh.reclassify();
    expect(await _dump(live), await _dump(fresh));
  } finally {
    await fresh.close();
  }
}

/// The derived tables as sets of strings, ids that autoincrement left out.
Future<Map<String, Set<String>>> _dump(FincyEngine engine) async {
  final db = engine.database;
  final groups = {for (final g in await db.select(db.txnGroups).get()) g.id: g};
  return {
    'class': {
      for (final r in await db.select(db.txnClassification).get())
        [
          r.txnId,
          r.ledgerClass,
          r.category,
          r.categorySource,
          r.merchantId,
          r.patternId,
          r.transferKind,
          r.linkedTxnId,
          r.unsure,
          groups[r.groupId]?.memberKey,
          r.groupRole,
          r.effectiveAmountPaise,
          r.effectiveDirection,
        ].join('|'),
    },
    'groups': {for (final g in groups.values) '${g.memberKey}|${g.status}'},
    'members': {
      for (final m in await db.select(db.txnGroupMembers).get())
        '${groups[m.groupId]?.memberKey}|${m.txnId}',
    },
    'patterns': {
      for (final p in await db.select(db.patternCandidates).get())
        [
          p.id,
          p.kind,
          p.ruleJson,
          p.category,
          p.status,
          p.evidence,
          p.factsJson,
        ].join('|'),
    },
  };
}
