import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/counterparty.dart';
import 'package:fincy_engine/src/parse/generic.dart' show isGenericTemplateId;
import 'package:fincy_engine/src/parse/parser.dart';
import 'package:fincy_engine/src/pipeline/ingest.dart' show banksOf;
import 'package:fincy_engine/src/pipeline/same_payment.dart' show fillLinked;
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

/// One real payment read twice: the user links the two rows so it counts once,
/// and can undo it.
void main() {
  late FincyEngine engine;
  var fingerprints = 0;

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  DateTime at(int day, [int hour = 10, int minute = 0]) =>
      DateTime.utc(2026, 12, day, hour, minute);

  /// A ledger row. With [channel] a message stands behind it; with null the
  /// user typed it in.
  Future<int> add({
    int rupees = 450,
    String direction = 'debit',
    DateTime? when,
    Channel? channel = Channel.sms,
    String bank = 'HDFC',
    String ledgerClass = 'spend',
    String? counterparty,
    String? upiId,
    String? reference,
    String? accountLast4,
    String? creditHint,
  }) async {
    final db = engine.database;
    final id = await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: rupees * 100,
            direction: direction,
            ledgerClass: ledgerClass,
            occurredAt: when ?? at(5),
            bank: bank,
            method: 'upi',
            counterparty: Value(counterparty),
            upiId: Value(upiId),
            reference: Value(reference),
            accountLast4: Value(accountLast4),
            creditHint: Value(creditHint),
          ),
        );
    if (channel != null) {
      final event = await db
          .into(db.sourceEvents)
          .insert(
            SourceEventsCompanion.insert(
              sender: 'VM-TEST',
              fingerprint: 'fp${++fingerprints}',
              receivedAt: when ?? at(5),
              outcome: 'parsed',
              bank: Value(bank),
              accountLast4: Value(accountLast4),
              channel: Value(channel.name),
            ),
          );
      await db
          .into(db.txnEvents)
          .insert(TxnEventsCompanion.insert(txnId: id, eventId: event));
    }
    await engine.reclassify();
    return id;
  }

  /// A message that reaches row [txnId] by itself.
  Future<int> join(
    int txnId,
    Channel channel, {
    String? bank,
    String? accountLast4,
  }) async {
    final db = engine.database;
    final event = await db
        .into(db.sourceEvents)
        .insert(
          SourceEventsCompanion.insert(
            sender: 'VM-TEST',
            fingerprint: 'fp${++fingerprints}',
            receivedAt: at(5),
            outcome: 'parsed',
            bank: Value(bank),
            accountLast4: Value(accountLast4),
            channel: Value(channel.name),
          ),
        );
    await db
        .into(db.txnEvents)
        .insert(TxnEventsCompanion.insert(txnId: txnId, eventId: event));
    return event;
  }

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  Future<LedgerEntry> entry(int id) async =>
      (await ledger()).singleWhere((e) => e.id == id);

  Future<Paise> spend() async => (await engine.monthSummary(2026, 12)).spend;

  Future<List<Map<String, Object?>>> rowsOf(String sql) async => [
    for (final r in await engine.database.customSelect(sql).get()) r.data,
  ];

  /// What a link writes to, as stored.
  Future<List<List<Map<String, Object?>>>> snapshot() async => [
    await rowsOf('SELECT * FROM transactions ORDER BY id'),
    await rowsOf('SELECT * FROM txn_events ORDER BY event_id'),
    await rowsOf(
      'SELECT txn_id, kind, value, subcategory FROM user_decisions '
      'ORDER BY txn_id, kind',
    ),
  ];

  /// [snapshot] with what the user sees of it.
  Future<List<Object>> state() async => [
    await snapshot(),
    (await spend()).value,
    [
      for (final e in await ledger())
        (e.id, e.amount, e.myShare, e.splitId, e.excluded, '${e.copyIds}'),
    ],
  ];

  Future<String?> decision(int txnId, String kind) async {
    final db = engine.database;
    final row =
        await (db.select(db.userDecisions)
              ..where((d) => d.txnId.equals(txnId) & d.kind.equals(kind)))
            .getSingleOrNull();
    return row?.value;
  }

  // HDFC card SMS. The IST date in the body is `h:m` + 5:30.
  IncomingSms cardSms(int h, int m) => smsOf(
    'Rs.450 spent on HDFC Bank Card x1234 at SWIGGY on '
    '2026-12-08:${(h + 5 + (m + 30) ~/ 60).toString().padLeft(2, '0')}:'
    '${((m + 30) % 60).toString().padLeft(2, '0')}:00.',
    at(8, h, m),
  );

  // Read as 15:30 IST, 10:00 UTC.
  IncomingEmail cardEmail() => emailOf(
    body:
        'Rs.450.00 is debited from your HDFC Bank Credit Card ending 1234 '
        'towards SWIGGY on 08 Dec, 2026 at 15:30:00.',
    at: at(8, 10, 20),
  );

  /// Two rows of one card payment, the first at [first] o'clock.
  Future<(int, int)> twice({int first = 10, int firstMinute = 0}) async {
    await engine.ingest([cardSms(first, firstMinute)]);
    final a = (await ledger()).single.id;
    await engine.ingest([cardSms(10, 5)]);
    final b = (await ledger()).singleWhere((e) => e.id != a).id;
    return (a, b);
  }

  test('linked copies count once', () async {
    final (a, b) = await twice();
    expect(await spend(), const Paise(90000));

    expect(await engine.linkSamePayment(a, b), (keptId: a, copyId: b));

    expect(await spend(), const Paise(45000));
    final only = (await ledger()).single;
    expect(
      [only.id, only.copyIds, only.directCopyIds],
      [
        a,
        [b],
        [b],
      ],
    );
    expect(await engine.isSettled(), isTrue);
    expect(await rowsOf('SELECT txn_id FROM txn_classification'), hasLength(1));
  });

  test(
    'the kept payment fills its blanks from the copy and keeps its own values',
    () async {
      final kept = await add(counterparty: 'ASHA', accountLast4: '1234');
      final copy = await add(
        channel: Channel.email,
        counterparty: 'ASHA K',
        upiId: 'asha@okaxis',
        reference: '634500000001',
        accountLast4: '9999',
        creditHint: 'refund',
      );
      await engine.setCategory(copy, 'food');
      await engine.setTransfer(copy, isTransfer: false);
      await engine.database
          .into(engine.database.userDecisions)
          .insert(
            UserDecisionsCompanion.insert(
              txnId: copy,
              kind: 'note',
              value: 'dinner',
              decidedAt: at(5),
            ),
          );

      await engine.linkSamePayment(kept, copy);

      final e = await entry(kept);
      expect(e.counterparty, 'ASHA');
      expect(e.accountLast4, '1234');
      expect(e.upiId, 'asha@okaxis');
      expect(e.category, 'food');
      expect(e.note, 'dinner');
      expect(e.looksRightConfirmed, isTrue);
      expect(e.channels, {Channel.sms, Channel.email});
      expect(await decision(kept, 'transfer'), 'false');
      final row = await engine.database.transactionById(kept);
      expect(row.reference, '634500000001');
      expect(row.creditHint, 'refund');
      // The copy keeps its own answers.
      expect(await decision(copy, 'category'), 'food');
    },
  );

  test('the kept payment keeps its own category', () async {
    final kept = await add();
    final copy = await add();
    await engine.setCategory(kept, 'bills');
    await engine.setCategory(copy, 'food');
    await engine.linkSamePayment(kept, copy);
    expect((await entry(kept)).category, 'bills');
  });

  test('undo restores both exactly', () async {
    final kept = await add();
    final copy = await add(
      channel: Channel.email,
      counterparty: 'ASHA',
      upiId: 'asha@okaxis',
      reference: '634500000001',
      accountLast4: '1234',
      creditHint: 'refund',
    );
    await engine.setCategory(copy, 'food');
    final before = await snapshot();

    await engine.linkSamePayment(kept, copy);
    await engine.unlinkSamePayment(copy);

    expect(await snapshot(), before);
    expect(await spend(), const Paise(90000));
    expect((await entry(kept)).copyIds, isEmpty);
    expect(await engine.isSettled(), isTrue);
  });

  test('undo keeps what the user changed after linking', () async {
    final kept = await add();
    final copy = await add(counterparty: 'ASHA');
    await engine.setCategory(copy, 'food');
    await engine.linkSamePayment(kept, copy);
    await engine.setCategory(kept, 'bills');

    await engine.unlinkSamePayment(copy);

    expect((await entry(kept)).category, 'bills');
    expect((await entry(kept)).counterparty, isNull);
    expect((await entry(copy)).category, 'food');
  });

  test('undo keeps the same answer the user gave again', () async {
    final kept = await add();
    final copy = await add();
    await engine.setCategory(copy, 'food');
    await engine.linkSamePayment(kept, copy);
    await engine.setCategory(kept, 'food');
    await engine.confirmLooksRight(kept);

    await engine.unlinkSamePayment(copy);

    expect(await decision(kept, 'category'), 'food');
    expect(await decision(kept, 'looksRight'), 'true');
  });

  test('undo takes back a copied category that was renamed since', () async {
    final custom = await engine.createCategory(
      name: 'Pets',
      icon: 'pets',
      colorIndex: 0,
    );
    final kept = await add();
    final copy = await add();
    await engine.setCategory(copy, custom.id);
    await engine.linkSamePayment(kept, copy);
    await engine.deleteCategory(custom.id, moveTo: 'bills');

    await engine.unlinkSamePayment(copy);

    expect(await decision(kept, 'category'), isNull);
    expect(await decision(copy, 'category'), 'bills');
  });

  test('a review-held row linked to a counted one counts', () async {
    final held = await add(ledgerClass: 'needsReview');
    final counted = await add();
    expect(await spend(), const Paise(45000));
    await engine.linkSamePayment(held, counted);
    expect((await ledger()).single.id, held);
    expect(await spend(), const Paise(45000));
    expect((await engine.monthSummary(2026, 12)).needsReview, 0);
  });

  test('both not a payment stays out of the totals', () async {
    final a = await add(ledgerClass: 'needsReview');
    final b = await add();
    await engine.setExcluded(a, excluded: true);
    await engine.setExcluded(b, excluded: true);
    await engine.linkSamePayment(a, b);
    expect(await spend(), const Paise(0));
    expect(await decision(a, 'looksRight'), isNull);
  });

  group('a kept "not a payment" row linked to a counted one', () {
    /// A split payment the user marked "not a payment", and a counted one.
    Future<(int, int)> pair() async {
      final split = await add();
      await engine.setSplitShare(
        split,
        splitId: 's1',
        myShare: const Paise(10000),
      );
      await engine.setExcluded(split, excluded: true);
      return (split, await add());
    }

    test('counts, and undo marks it again', () async {
      final (split, counted) = await pair();
      final before = (await snapshot()).last;

      expect(await engine.linkSamePayment(counted, split), (
        keptId: split,
        copyId: counted,
      ));
      expect(await spend(), const Paise(10000));
      expect(await decision(split, 'exclude'), isNull);
      expect(await decision(split, 'looksRight'), 'true');

      await engine.unlinkSamePayment(counted);
      expect((await snapshot()).last, before);
      expect(await spend(), const Paise(45000));
    });

    test('stays marked when the user marks it again before undo', () async {
      final (split, counted) = await pair();
      await engine.linkSamePayment(counted, split);
      await engine.setExcluded(split, excluded: true);

      await engine.unlinkSamePayment(counted);

      expect(await decision(split, 'exclude'), 'true');
      expect((await entry(split)).excluded, isTrue);
    });
  });

  group('the kept payment', () {
    test('is the split one', () async {
      final a = await add();
      final b = await add();
      await engine.setSplitShare(b, splitId: 's1', myShare: const Paise(100));
      expect(await engine.linkSamePayment(a, b), (keptId: b, copyId: a));
    });

    test('is the settled one', () async {
      final a = await add();
      final b = await add();
      await engine.setSettlementLink(
        b,
        settlementId: 'x1',
        settled: const Paise(100),
      );
      expect(await engine.linkSamePayment(a, b), (keptId: b, copyId: a));
    });

    /// A debit and a credit with one person, which Fincy offers to club.
    Future<(int, int)> pair() async {
      final paid = await add(counterparty: 'ASHA');
      final back = await add(
        rupees: 200,
        direction: 'credit',
        ledgerClass: 'income',
        counterparty: 'ASHA',
        when: at(6),
      );
      return (paid, back);
    }

    Future<int> groupId() async =>
        (await engine.watchLinkSuggestions().first).single.id;

    test('is the clubbed one, which also refuses the copy', () async {
      final (paid, back) = await pair();
      final group = await groupId();
      await engine.clubGroup(group);
      final other = await add();

      expect(await engine.linkSamePayment(other, paid), (
        keptId: paid,
        copyId: other,
      ));
      await expectLater(
        engine.editGroup(group, memberTxnIds: {paid, back, other}),
        throwsArgumentError,
      );
    });

    test('a copy leaves a suggested group', () async {
      final (paid, _) = await pair();
      final other = await add();
      expect(await engine.linkSamePayment(other, paid), (
        keptId: other,
        copyId: paid,
      ));
      // The kept row took the payee, so it is offered with the credit now.
      final offered = await engine.watchLinkSuggestions().first;
      expect(offered.single.members.map((m) => m.id), isNot(contains(paid)));
    });

    test('a copy stays in a group the user keeps separate', () async {
      final (paid, back) = await pair();
      final group = await groupId();
      await engine.keepSeparate(group);
      final other = await add();
      await engine.linkSamePayment(other, paid);
      expect((await engine.groupDetail(group))!.members.map((m) => m.id), [
        back,
      ]);
      await engine.unlinkSamePayment(paid);
      expect((await engine.groupDetail(group))!.members.map((m) => m.id), [
        paid,
        back,
      ]);
    });

    test('a group whose payments are all copies is gone', () async {
      final (paid, back) = await pair();
      final group = await groupId();
      await engine.keepSeparate(group);
      await engine.linkSamePayment(await add(), paid);
      final other = await add(
        rupees: 200,
        direction: 'credit',
        ledgerClass: 'income',
      );
      await engine.linkSamePayment(other, back);
      expect((await entry(other)).copyIds, [back]);

      expect(await engine.groupDetail(group), isNull);
      expect(await engine.groupCandidates(group), isEmpty);
      // The kept rows took the payee and are offered as a group of their own.
      final offered = await engine.watchLinkSuggestions().first;
      expect(offered.map((g) => g.id), isNot(contains(group)));
    });

    test('is not the excluded one', () async {
      final a = await add();
      final b = await add();
      await engine.setExcluded(a, excluded: true);
      expect(await engine.linkSamePayment(a, b), (keptId: b, copyId: a));
    });

    test('is not the hand-added one', () async {
      final a = await add(channel: null);
      final b = await add();
      expect(await engine.linkSamePayment(a, b), (keptId: b, copyId: a));
    });

    test('nothing is written when both are tied', () async {
      final a = await add();
      final b = await add();
      await engine.setSplitShare(a, splitId: 's1', myShare: const Paise(100));
      await engine.setSettlementLink(
        b,
        settlementId: 'x1',
        settled: const Paise(100),
      );
      final before = await snapshot();
      expect(await engine.linkSamePayment(a, b), isNull);
      expect(await snapshot(), before);
    });
  });

  test('three copies, and undo of a chain', () async {
    final a = await add(counterparty: 'ASHA');
    final b = await add(upiId: 'asha@okaxis');
    final c = await add();
    final d = await add();
    final before = await snapshot();

    await engine.linkSamePayment(a, b);
    await engine.linkSamePayment(a, c);
    // `a`, with its copies, becomes a copy itself.
    await engine.linkSamePayment(d, a);

    var e = (await ledger()).single;
    expect(
      [e.id, e.copyIds, e.directCopyIds],
      [
        d,
        [a, b, c],
        [a],
      ],
    );
    expect(await spend(), const Paise(45000));

    await engine.unlinkSamePayment(a);
    e = await entry(a);
    expect(
      [e.copyIds, e.directCopyIds],
      [
        [b, c],
        [b, c],
      ],
    );
    await engine.unlinkSamePayment(b);
    await engine.unlinkSamePayment(c);
    expect(await snapshot(), before);
  });

  test(
    'undo of a copy of a copy takes its message back from the root',
    () async {
      final a = await add();
      final b = await add();
      final c = await add();
      await engine.linkSamePayment(a, b);
      await engine.linkSamePayment(c, a);

      await engine.unlinkSamePayment(b);

      expect((await entry(b)).channels, {Channel.sms});
      expect((await entry(c)).copyIds, [a]);
    },
  );

  group('a rescan', () {
    test('keeps the link', () async {
      final (a, b) = await twice();
      await engine.linkSamePayment(a, b);
      await engine
          .rescan(
            FakeArchive([
              (id: 1, sms: cardSms(10, 0)),
              (id: 2, sms: cardSms(10, 5)),
            ]),
          )
          .drain<void>();
      expect((await ledger()).single.copyIds, [b]);
      expect(await spend(), const Paise(45000));
    });

    test('does not retract a generic reading that has a copy', () async {
      final sms = smsOf(
        'Rs 450.00 paid to SAMPLE STORE from A/c XX1234 on 05-12-26',
        at(5),
      );
      await engine.ingest([sms]);
      final kept = (await ledger()).single.id;
      expect((await storedTemplateIds(engine)).map(isGenericTemplateId), [
        true,
      ]);
      final copy = await engine.addManualExpense(
        amount: const Paise(45000),
        occurredAt: at(5),
        label: 'store',
      );
      // Both "not a payment", then taken back: nothing is decided on the kept
      // row, and one message stands behind it.
      await engine.setExcluded(kept, excluded: true);
      await engine.setExcluded(copy, excluded: true);
      await engine.linkSamePayment(kept, copy);
      await engine.clearCategory(kept);
      await engine.setExcluded(kept, excluded: false);
      // An older bundle read another amount from the message.
      await engine.database.customStatement(
        'UPDATE source_events SET amount_paise = 99900',
      );

      await engine.rescan(FakeArchive([(id: 1, sms: sms)])).drain<void>();

      final only = (await ledger()).single;
      expect(
        [only.id, only.copyIds],
        [
          kept,
          [copy],
        ],
      );
    });
  });

  test(
    'a hidden copy is no typed entry a rescan holds a payment for',
    () async {
      final (a, b) = await twice();
      await engine.linkSamePayment(a, b);

      await engine
          .rescan(
            FakeArchive([
              (id: 1, sms: cardSms(10, 0)),
              (id: 2, sms: cardSms(10, 5)),
              (id: 3, sms: cardSms(12, 0)),
            ]),
          )
          .drain<void>();

      expect(await spend(), const Paise(90000));
    },
  );

  test(
    'a rescan holds nothing for an entry linked away since it began',
    () async {
      final entry = await engine.addManualExpense(
        amount: const Paise(45000),
        occurredAt: at(8),
        label: 'tea',
      );
      final other = await add(when: at(20));
      final archive = FakeArchive([
        (id: 1, sms: cardSms(10, 0)),
        (id: 2, sms: smsOf('Rs 5 credited to a/c XX9999', at(9))),
      ]);

      var linked = false;
      await for (final _ in engine.rescan(archive, pageLimit: 1)) {
        if (linked) continue;
        linked = true;
        expect((await engine.linkSamePayment(entry, other))!.copyId, entry);
      }

      final made = (await ledger()).singleWhere(
        (e) => e.amount == const Paise(45000) && e.id != other,
      );
      expect(made.ledgerClass, LedgerClass.spend);
    },
  );

  test(
    'a rescan holds nothing for an entry kept over a message since',
    () async {
      final entry = await engine.addManualExpense(
        amount: const Paise(45000),
        occurredAt: at(8),
        label: 'tea',
      );
      await engine.setSplitShare(entry, splitId: 's1', myShare: const Paise(1));
      final other = await add(when: at(20));
      final archive = FakeArchive([
        (id: 1, sms: cardSms(10, 0)),
        (id: 2, sms: smsOf('Rs 5 credited to a/c XX9999', at(9))),
      ]);

      var linked = false;
      await for (final _ in engine.rescan(archive, pageLimit: 1)) {
        if (linked) continue;
        linked = true;
        expect((await engine.linkSamePayment(entry, other))!.keptId, entry);
      }

      final made = (await ledger()).singleWhere(
        (e) => e.amount == const Paise(45000) && e.id != entry,
      );
      expect(made.ledgerClass, LedgerClass.spend);
    },
  );

  group('a kept payment with no bank of its own takes the copy\'s', () {
    final started = DateTime.utc(2026, 12);

    IncomingSms canara(String kind, int rupees, int balance, DateTime when) =>
        smsOf(
          'An amount of INR $rupees.00 has been $kind to your account XXX111 '
          'on ${when.day.toString().padLeft(2, '0')}/12/2026. Total Avail.bal '
          'INR $balance.00.- Canara Bank',
          when,
          sender: 'VM-CANBNK',
        );

    /// A credit on 5 Dec and a ₹500 debit at 10:00 on 6 Dec, both quoting
    /// the balance: the id of the debit.
    Future<int> debit() async {
      await engine.balanceGaps(now: started);
      await engine.ingest([canara('CREDITED', 10000, 10000, at(5))]);
      await engine.ingest([canara('DEBITED', 500, 9500, at(6))]);
      return (await ledger())
          .singleWhere((e) => e.direction == Direction.debit)
          .id;
    }

    Future<int> typed(int rupees, DateTime when, int share) async {
      final id = await engine.addManualExpense(
        amount: Paise(rupees * 100),
        occurredAt: when,
        label: 'rent',
      );
      await engine.setSplitShare(
        id,
        splitId: 's1',
        myShare: Paise(share * 100),
      );
      return id;
    }

    Future<String> bankOf(int id) async =>
        (await engine.database.transactionById(id)).bank;

    test('from a payment app, so no balance gap appears', () async {
      final sms = await debit();
      await engine.ingestNotifications([
        notificationOf(text: 'You paid ₹500.00 to SWIGGY', at: at(6, 9)),
      ]);
      final app = (await ledger())
          .singleWhere((e) => e.channels.contains(Channel.notification))
          .id;
      final before = await snapshot();

      expect(await engine.linkSamePayment(app, sms), (
        keptId: app,
        copyId: sms,
      ));

      expect(await bankOf(app), 'Canara');
      expect(await engine.balanceGaps(now: at(13)), isEmpty);
      await engine.unlinkSamePayment(sms);
      expect(await snapshot(), before);
    });

    test('from a typed entry, which a statement then lists once', () async {
      final sms = await debit();
      final entry = await typed(500, at(6, 9), 250);
      final before = await snapshot();

      expect(await engine.linkSamePayment(entry, sms), (
        keptId: entry,
        copyId: sms,
      ));

      expect(await engine.balanceGaps(now: at(13)), isEmpty);
      final reading = StatementReading(
        bankId: 'canara',
        accountLast4: '111',
        from: DateTime.utc(2026, 12, 6),
        to: DateTime.utc(2026, 12, 6),
        rows: [
          StatementRow(
            day: DateTime.utc(2026, 12, 6),
            amount: const Paise(50000),
            direction: Direction.debit,
            balance: const Paise(950000),
            payee: CounterpartyName.tryFrom('ASHA'),
            reference: null,
            positionInDay: 0,
          ),
        ],
        unreadable: 0,
      );
      expect(
        (await engine.previewStatement(
          reading,
          bank: 'Canara',
          accountLast4: '111',
        )).toAdd,
        0,
      );
      expect(await spend(), const Paise(25000));
      await engine.unlinkSamePayment(sms);
      expect(await snapshot(), before);
    });

    test('from a typed entry, which a later email then joins', () async {
      await engine.ingest([cardSms(10, 0)]);
      final sms = (await ledger()).single.id;
      final entry = await typed(450, at(8), 200);
      final before = await snapshot();
      await engine.linkSamePayment(entry, sms);
      await engine.unlinkSamePayment(sms);
      expect(await snapshot(), before);
      await engine.linkSamePayment(entry, sms);

      await engine.ingestEmails([cardEmail()]);

      expect((await ledger()).single.id, entry);
      expect(await spend(), const Paise(20000));
    });

    test('and keeps a bank changed since, on undo', () async {
      final sms = await debit();
      final entry = await typed(500, at(6, 9), 250);
      await engine.linkSamePayment(entry, sms);
      await engine.database.customStatement(
        "UPDATE transactions SET bank = 'HDFC' WHERE id = $entry",
      );

      await engine.unlinkSamePayment(sms);

      expect(await bankOf(entry), 'HDFC');
    });
  });

  group('bank and account come as one pair', () {
    Future<String?> account(int id) async =>
        (await engine.database.transactionById(id)).accountLast4;
    Future<String> bank(int id) async =>
        (await engine.database.transactionById(id)).bank;

    test('no account of another bank is filled, and its statement adds '
        'nothing', () async {
      final kept = await add();
      final copy = await add(bank: 'Canara', accountLast4: '111');
      await engine.linkSamePayment(kept, copy);
      expect(await account(kept), isNull);

      final added = await engine.importStatement(
        StatementReading(
          bankId: 'hdfc',
          accountLast4: '222',
          from: at(5),
          to: at(5),
          rows: [
            StatementRow(
              day: DateTime.utc(2026, 12, 5),
              amount: const Paise(45000),
              direction: Direction.debit,
              balance: const Paise(100000),
              payee: null,
              reference: null,
              positionInDay: 0,
            ),
          ],
          unreadable: 0,
        ),
        bank: 'HDFC',
        accountLast4: '222',
      );
      expect(added, 0);
      expect(await spend(), const Paise(45000));
    });

    test('no bank is filled over another account', () async {
      final kept = await add(
        channel: null,
        bank: 'Manual',
        accountLast4: '222',
      );
      final before = await snapshot();
      final copy = await add(channel: null, accountLast4: '111');
      await engine.setExcluded(copy, excluded: true);
      await engine.linkSamePayment(kept, copy);

      expect((await bank(kept), await account(kept)), ('Manual', '222'));
      await engine.unlinkSamePayment(copy);
      expect((await snapshot()).first.first, before.first.single);
    });

    test('an account of the same bank, or of none, is filled', () async {
      final kept = await add(bank: 'SBI');
      await engine.linkSamePayment(
        kept,
        await add(bank: 'State Bank of India', accountLast4: '111'),
      );
      expect((await bank(kept), await account(kept)), ('SBI', '111'));

      final other = await add(rupees: 90);
      await engine.linkSamePayment(
        other,
        await add(rupees: 90, bank: 'Google Pay', accountLast4: '222'),
      );
      expect((await bank(other), await account(other)), ('HDFC', '222'));
    });

    test('undo takes no account of another bank from a copy left', () async {
      final kept = await add();
      final a = await add(accountLast4: '111');
      final b = await add(bank: 'Canara', accountLast4: '222');
      await engine.linkSamePayment(kept, a);
      await engine.linkSamePayment(kept, b);

      await engine.unlinkSamePayment(a);

      expect((await bank(kept), await account(kept)), ('HDFC', null));
    });

    test('undo takes no bank over another account from a copy left', () async {
      final kept = await add(
        channel: null,
        bank: 'Manual',
        accountLast4: '222',
      );
      final a = await add(accountLast4: '222');
      final b = await add(bank: 'Canara', accountLast4: '333');
      // Marked "not a payment", so the typed entry is the one kept.
      await engine.setExcluded(a, excluded: true);
      await engine.setExcluded(b, excluded: true);
      expect((await engine.linkSamePayment(kept, a))!.keptId, kept);
      expect((await engine.linkSamePayment(kept, b))!.keptId, kept);

      await engine.unlinkSamePayment(a);

      expect((await bank(kept), await account(kept)), ('Manual', '222'));
    });

    test('undo gives the pair of the copy left', () async {
      final kept = await add(channel: null, bank: 'Manual');
      final a = await add(accountLast4: '111');
      final b = await add(bank: 'Canara', accountLast4: '222');
      await engine.setExcluded(a, excluded: true);
      await engine.setExcluded(b, excluded: true);
      expect((await engine.linkSamePayment(kept, a))!.keptId, kept);
      expect((await engine.linkSamePayment(kept, b))!.keptId, kept);

      await engine.unlinkSamePayment(a);

      expect((await bank(kept), await account(kept)), ('Canara', '222'));
      await engine.unlinkSamePayment(b);
      expect((await bank(kept), await account(kept)), ('Manual', null));
    });
  });

  group('a statement matches a payment by any reading of it', () {
    Future<int> typed({String? accountLast4}) async {
      final id = await engine.addManualExpense(
        amount: const Paise(45000),
        occurredAt: at(5),
        label: 'tea',
        bank: accountLast4 == null ? null : 'Manual',
        accountLast4: accountLast4,
      );
      await engine.setSplitShare(
        id,
        splitId: 's1',
        myShare: const Paise(20000),
      );
      return id;
    }

    /// Imports a one-line statement of [bank] and returns how many it added.
    Future<int> import(String account, {String bank = 'HDFC', String? payee}) =>
        engine.importStatement(
          StatementReading(
            bankId: bank.toLowerCase(),
            accountLast4: account,
            from: DateTime.utc(2026, 12, 5),
            to: DateTime.utc(2026, 12, 5),
            rows: [
              StatementRow(
                day: DateTime.utc(2026, 12, 5),
                amount: const Paise(45000),
                direction: Direction.debit,
                balance: const Paise(100000),
                payee: payee == null ? null : CounterpartyName.tryFrom(payee),
                reference: null,
                positionInDay: 0,
              ),
            ],
            unreadable: 0,
          ),
          bank: bank,
          accountLast4: account,
        );

    test('a typed entry linked to a notification of it', () async {
      final entry = await typed();
      final app = await add(channel: Channel.notification, bank: 'Google Pay');
      expect((await engine.linkSamePayment(entry, app))!.keptId, entry);

      expect(await import('111'), 0);
      expect(await spend(), const Paise(20000));
    });

    test('a typed entry linked to an SMS of another account', () async {
      final entry = await typed(accountLast4: '222');
      final sms = await add(accountLast4: '111');
      expect((await engine.linkSamePayment(entry, sms))!.keptId, entry);

      expect(await import('222'), 0);
      expect(await import('111'), 0);
      expect(await spend(), const Paise(20000));
    });

    test('a payment and its copy of another bank, at any depth', () async {
      final kept = await add(accountLast4: '111');
      final copy = await add(bank: 'Canara', accountLast4: '333');
      final under = await add(bank: 'ICICI', accountLast4: '444');
      await engine.linkSamePayment(copy, under);
      await engine.linkSamePayment(kept, copy);

      expect(await import('111'), 0);
      expect(await import('333', bank: 'Canara'), 0);
      expect(await import('444', bank: 'ICICI'), 0);
      expect(await spend(), const Paise(45000));
      // No reading of it is on this account.
      expect(await import('999', bank: 'Canara'), 1);
    });

    // Another real payment of the same amount: it must be added.
    test('but not another bank\'s, by a copy that names no bank', () async {
      for (final (channel, bank) in [
        (null, 'Manual'),
        (Channel.notification, 'Google Pay'),
      ]) {
        final kept = await add(accountLast4: '111');
        final copy = await add(channel: channel, bank: bank);
        expect((await engine.linkSamePayment(kept, copy))!.keptId, kept);
      }

      expect(await import('333', bank: 'Canara'), 1);
      expect(await import('222'), 1);
      expect(await import('111'), 0);
    });

    test('but not by a bank or account the link filled', () async {
      final entry = await typed();
      final sms = await add();
      expect((await engine.linkSamePayment(entry, sms))!.keptId, entry);
      expect((await engine.database.transactionById(entry)).bank, 'HDFC');

      expect(await import('333', bank: 'Canara'), 1);
      expect(await import('111'), 0);
    });

    test('but not a card payment that names no account', () async {
      for (final bank in ['Manual', 'HDFC']) {
        final card = await add();
        await engine.database.customStatement(
          "UPDATE transactions SET method = 'card' WHERE id = $card",
        );
        final copy = await add(channel: null, bank: bank);
        expect((await engine.linkSamePayment(card, copy))!.keptId, card);
      }
      final card = await add();
      await engine.database.customStatement(
        "UPDATE transactions SET method = 'card' WHERE id = $card",
      );
      final entry = await typed();
      expect((await engine.linkSamePayment(entry, card))!.keptId, entry);

      expect(await import('222'), 1);
    });

    test('also when a later message says it was a debit card', () async {
      final entry = await typed();
      final sms = await add(accountLast4: '1234');
      await engine.database.customStatement(
        "UPDATE transactions SET method = 'card' WHERE id = $sms",
      );
      expect((await engine.linkSamePayment(entry, sms))!.keptId, entry);
      final email = await join(entry, Channel.email, accountLast4: '1234');
      await engine.database.customStatement(
        "UPDATE source_events SET template_id = 'generic.debit_card' "
        'WHERE id = $email',
      );

      expect(await import('7777'), 0);
      expect(await spend(), const Paise(20000));
    });

    test('but the bank of one and the account of another are one', () async {
      final sms = await add();
      final app = await add(
        channel: Channel.notification,
        bank: 'Google Pay',
        accountLast4: '222',
      );
      expect((await engine.linkSamePayment(sms, app))!.keptId, sms);

      expect(await import('222', bank: 'Canara'), 1);
      expect(await import('999'), 1);
      expect(await import('222'), 0);
    });

    test('but the longer of two endings of one account decides', () async {
      final sms = await add(accountLast4: '773');
      final email = await add(channel: Channel.email, accountLast4: '2773');
      expect((await engine.linkSamePayment(sms, email))!.keptId, sms);

      expect(await import('1773'), 1);
      expect(await import('2773'), 0);
    });

    test('a bank app\'s alert only by the account of the other', () async {
      final sms = await add(accountLast4: '111', counterparty: 'ZOMATO');
      final app = await add(
        channel: Channel.notification,
        bank: 'ICICI',
        counterparty: 'ZOMATO',
      );
      expect((await engine.linkSamePayment(app, sms))!.keptId, app);

      expect(await import('333', bank: 'Canara', payee: 'ZOMATO'), 1);
      expect(await import('444', bank: 'ICICI', payee: 'ZOMATO'), 1);
      expect(await import('111', payee: 'ZOMATO'), 0);
    });

    test('a typed entry linked to a bank app\'s alert, by its payee', () async {
      final entry = await typed();
      final app = await add(
        channel: Channel.notification,
        bank: 'ICICI',
        counterparty: 'ZOMATO',
      );
      expect((await engine.linkSamePayment(entry, app))!.keptId, entry);

      expect(await import('333', bank: 'Canara', payee: 'SWIGGY'), 1);
      expect(await import('111', payee: 'ZOMATO'), 0);
      expect(await spend(), const Paise(65000));
    });

    test('but not by a typed bank with less than a message says', () async {
      final sms = await add(accountLast4: '111');
      final entry = await add(channel: null);
      expect((await engine.linkSamePayment(sms, entry))!.keptId, sms);

      expect(await import('222'), 1);
      expect(await import('111'), 0);
    });

    test(
      'but not another bank\'s, by a typed bank and a payment app',
      () async {
        final entry = await add(channel: null);
        final app = await add(
          channel: Channel.notification,
          bank: 'Google Pay',
        );
        await engine.setSplitShare(
          entry,
          splitId: 's1',
          myShare: const Paise(20000),
        );
        expect((await engine.linkSamePayment(entry, app))!.keptId, entry);

        expect(await import('333', bank: 'Canara'), 1);
        expect(await import('111'), 0);
      },
    );
  });

  test('a possible twin linked to its payment counts once, and is held again '
      'on undo', () async {
    final kept = await add(channel: Channel.notification, bank: 'Google Pay');
    final twin = await add(
      channel: Channel.notification,
      bank: 'PhonePe',
      ledgerClass: 'needsReview',
    );
    await engine.database.customStatement(
      "UPDATE source_events SET reason = 'twin:$kept' WHERE id = "
      '(SELECT event_id FROM txn_events WHERE txn_id = $twin)',
    );
    await engine.reclassify();
    final before = await entry(twin);

    expect((await engine.linkSamePayment(kept, twin))!.keptId, kept);
    expect(await spend(), const Paise(45000));
    expect((await ledger()).map((e) => e.id), [kept]);

    await engine.unlinkSamePayment(twin);
    expect((await entry(twin)).ledgerClass, before.ledgerClass);
    expect(await spend(), const Paise(45000));
  });

  group('a copied category keeps its subcategory', () {
    Future<String> pick(int id) async => (await entry(id)).pick;

    test('which undo takes back', () async {
      final kept = await add();
      final copy = await add();
      await engine.setCategory(copy, 'transport/auto');

      await engine.linkSamePayment(kept, copy);
      expect(await pick(kept), 'transport/auto');

      await engine.unlinkSamePayment(copy);
      expect(await decision(kept, 'category'), isNull);
      expect(await pick(copy), 'transport/auto');
    });

    test('but not over the kept one\'s own', () async {
      final kept = await add();
      final copy = await add();
      await engine.setCategory(kept, 'transport');
      await engine.setCategory(copy, 'transport/auto');

      await engine.linkSamePayment(kept, copy);
      expect(await pick(kept), 'transport');

      await engine.unlinkSamePayment(copy);
      expect(await pick(kept), 'transport');
      expect(await pick(copy), 'transport/auto');
    });
  });

  test('undo takes a bank and account from one reading', () async {
    final kept = await add(channel: Channel.notification, bank: 'Google Pay');
    final a = await add(accountLast4: '111');
    final b = await add(bank: 'Google Pay', accountLast4: '222');
    final c = await add(bank: 'Canara', accountLast4: '333');
    for (final copy in [a, b, c]) {
      expect((await engine.linkSamePayment(kept, copy))!.keptId, kept);
    }

    await engine.unlinkSamePayment(a);

    final row = await engine.database.transactionById(kept);
    expect((row.bank, row.accountLast4), ('Canara', '333'));
  });

  test('undo of one of two links made in a second leaves the other\'s '
      'answer', () async {
    final kept = await add();
    final first = await add();
    final second = await add();
    await engine.setCategory(first, 'food');
    await engine.setCategory(second, 'food');
    await engine.linkSamePayment(kept, first);
    await engine.clearCategory(kept);
    await engine.linkSamePayment(kept, second);

    await engine.unlinkSamePayment(first);

    expect(await decision(kept, 'category'), 'food');
  });

  group('a link that was saved is not an error when classify fails', () {
    Future<void> breakClassify() => engine.database.customStatement(
      'CREATE TRIGGER no_class BEFORE INSERT ON txn_classification '
      "BEGIN SELECT RAISE(ABORT, 'classify broke'); END",
    );

    Future<void> repair() async {
      await engine.database.customStatement('DROP TRIGGER no_class');
      await engine.classifyIfDirty();
      expect(await engine.isSettled(), isTrue);
    }

    test('linking', () async {
      final a = await add();
      final b = await add();
      await breakClassify();

      expect(await engine.linkSamePayment(a, b), (keptId: a, copyId: b));

      expect((await ledger()).single.id, a);
      expect(await spend(), const Paise(45000));
      await repair();
    });

    test('undo, of one link and of all', () async {
      final a = await add();
      final b = await add();
      await engine.linkSamePayment(a, b);
      await breakClassify();

      await engine.unlinkSamePayment(b);
      expect(await spend(), const Paise(90000));
      await repair();

      await engine.linkSamePayment(a, b);
      await breakClassify();
      await engine.unlinkAllCopies(a);
      expect(await spend(), const Paise(90000));
      await repair();
    });
  });

  group('the hint a link filled', () {
    Future<(int, int)> linked() async {
      await engine.ingest([
        smsOf(
          'Rs.450.00 credited to your HDFC Bank A/c XX1234 on 05-12-26. UPI '
          'Ref No 634500000001.',
          at(5),
        ),
      ]);
      final kept = (await ledger()).single.id;
      final copy = await add(
        direction: 'credit',
        ledgerClass: 'income',
        creditHint: 'interest',
      );
      await engine.linkSamePayment(kept, copy);
      return (kept, copy);
    }

    Future<String?> hint(int id) async =>
        (await engine.database.transactionById(id)).creditHint;

    test('goes on undo', () async {
      final (kept, copy) = await linked();
      expect(await hint(kept), 'interest');

      await engine.unlinkSamePayment(copy);

      expect(await hint(kept), isNull);
    });

    test('stays when a message on the kept row says it too', () async {
      final (kept, copy) = await linked();
      await engine.ingest([
        smsOf(
          'Interest of Rs.450.00 credited to your HDFC Bank A/c XX1234 on '
          '05-12-26. UPI Ref No 634500000001.',
          at(5),
        ),
      ]);
      expect((await ledger()).single.id, kept);
      expect(await rowsOf('SELECT 1 FROM txn_events'), hasLength(3));

      await engine.unlinkSamePayment(copy);

      expect(await hint(kept), 'interest');
    });

    test('becomes what a message on the kept row says', () async {
      final (kept, copy) = await linked();
      await engine.ingest([
        smsOf(
          'Cashback of Rs.450.00 credited to your HDFC Bank A/c XX1234 on '
          '05-12-26. UPI Ref No 634500000001.',
          at(5),
        ),
      ]);
      expect((await ledger()).single.id, kept);

      await engine.unlinkSamePayment(copy);

      expect(await hint(kept), 'cashback');
    });
  });

  test('a later email near the copy joins the kept payment', () async {
    // Ten hours apart: the email fits only the copy's time.
    final (a, b) = await twice(first: 0);
    await engine.linkSamePayment(a, b);
    await engine.ingestEmails([cardEmail()]);
    final only = (await ledger()).single;
    expect(
      [only.id, only.channels],
      [
        a,
        {Channel.sms, Channel.email},
      ],
    );
    expect(await spend(), const Paise(45000));
  });

  test('a later email near both fits one payment, not two', () async {
    final (a, b) = await twice();
    await engine.linkSamePayment(a, b);
    await engine.ingestEmails([cardEmail()]);
    final only = (await ledger()).single;
    expect(
      [only.id, only.channels],
      [
        a,
        {Channel.sms, Channel.email},
      ],
    );
  });

  test(
    'a later message near the copy joins when the kept row is near',
    () async {
      // 10:00 and 10:40: the notification is within 15 minutes of the copy only.
      await engine.ingest([cardSms(10, 0)]);
      final a = (await ledger()).single.id;
      await engine.ingest([cardSms(10, 40)]);
      final b = (await ledger()).singleWhere((e) => e.id != a).id;
      await engine.linkSamePayment(a, b);

      await engine.ingestNotifications([
        notificationOf(text: 'You paid ₹450.00 to SWIGGY', at: at(8, 10, 42)),
      ]);

      final only = (await ledger()).single;
      expect(only.id, a);
      expect(only.channels, {Channel.sms, Channel.notification});
    },
  );

  test('a second real payment keeps its own row', () async {
    final (a, b) = await twice();
    await engine.linkSamePayment(a, b);
    await engine.ingest([cardSms(10, 30)]);
    expect(await ledger(), hasLength(2));
    expect(await spend(), const Paise(90000));
  });

  test('the fast classify leaves a copy out', () async {
    await engine.close();
    engine = await openTestEngine(fullClassifyDelay: const Duration(hours: 1));
    final (a, b) = await twice();
    await engine.linkSamePayment(a, b);
    await engine.ingest([cardSms(10, 30)]);
    expect(
      await rowsOf('SELECT 1 FROM txn_classification WHERE txn_id = $b'),
      isEmpty,
    );
  });

  test('statement import adds nothing for the pair, and adds a second real '
      'payment', () async {
    final a = await add();
    final b = await add();
    await engine.linkSamePayment(a, b);
    StatementReading reading(int lines) => StatementReading(
      bankId: 'hdfc',
      accountLast4: null,
      from: DateTime.utc(2026, 12, 5),
      to: DateTime.utc(2026, 12, 5),
      rows: [
        for (var i = 0; i < lines; i++)
          StatementRow(
            day: DateTime.utc(2026, 12, 5),
            amount: const Paise(45000),
            direction: Direction.debit,
            balance: Paise(100000 - i * 45000),
            payee: CounterpartyName.tryFrom('ASHA'),
            reference: null,
            positionInDay: i,
          ),
      ],
      unreadable: 0,
    );
    Future<StatementPreview> preview(int lines) => engine.previewStatement(
      reading(lines),
      bank: 'HDFC',
      accountLast4: null,
    );
    expect((await preview(1)).toAdd, 0);
    expect((await preview(2)).toAdd, 1);
  });

  test('a statement line on the day of a copy is the kept payment', () async {
    final a = await add(when: at(5));
    final b = await add(when: at(8));
    await engine.linkSamePayment(a, b);
    Future<int> toAdd(int lines) async => (await engine.previewStatement(
      StatementReading(
        bankId: 'hdfc',
        accountLast4: null,
        from: DateTime.utc(2026, 12, 8),
        to: DateTime.utc(2026, 12, 8),
        rows: [
          for (var i = 0; i < lines; i++)
            StatementRow(
              day: DateTime.utc(2026, 12, 8),
              amount: const Paise(45000),
              direction: Direction.debit,
              balance: Paise(100000 - i * 45000),
              payee: CounterpartyName.tryFrom('ASHA'),
              reference: null,
              positionInDay: i,
            ),
        ],
        unreadable: 0,
      ),
      bank: 'HDFC',
      accountLast4: null,
    )).toAdd;

    expect(await toAdd(1), 0);
    expect(await toAdd(2), 1);
  });

  test('every link under a kept payment is undone at once', () async {
    final a = await add(counterparty: 'ASHA');
    final b = await add(upiId: 'asha@okaxis');
    final c = await add(reference: '634500000001');
    final d = await add();
    final before = await snapshot();
    await expectLater(engine.unlinkAllCopies(d), throwsArgumentError);
    await engine.linkSamePayment(b, c);
    await engine.linkSamePayment(a, b);
    await engine.linkSamePayment(d, a);
    await expectLater(engine.unlinkAllCopies(a), throwsArgumentError);

    await engine.unlinkAllCopies(d);

    expect(await snapshot(), before);
    expect(await ledger(), hasLength(4));
    expect(await engine.isSettled(), isTrue);
  });

  test('balance checks count the pair once', () async {
    final started = DateTime.utc(2026, 12);
    await engine.balanceGaps(now: started);
    IncomingSms canara(String kind, int rupees, int balance, DateTime when) =>
        smsOf(
          'An amount of INR $rupees.00 has been $kind to your account XXX111 '
          'on ${when.day.toString().padLeft(2, '0')}/12/2026. Total Avail.bal '
          'INR $balance.00.- Canara Bank',
          when,
          sender: 'VM-CANBNK',
        );
    await engine.ingest([
      canara('CREDITED', 10000, 10000, at(5)),
      canara('DEBITED', 500, 9500, at(6)),
      canara('DEBITED', 500, 9500, at(6, 10, 5)),
    ]);
    expect(await engine.balanceGaps(now: at(13)), isNotEmpty);
    final debits = [
      for (final e in await ledger())
        if (e.direction == Direction.debit) e.id,
    ];
    await engine.linkSamePayment(debits.first, debits.last);
    expect(await engine.balanceGaps(now: at(13)), isEmpty);
  });

  test('a copy is not the first payment a budget is suggested from', () async {
    final kept = await add(when: DateTime.utc(2026, 11, 28));
    final copy = await add(when: DateTime.utc(2026, 11, 1, 10));
    final now = DateTime.utc(2026, 12, 10);
    expect(await engine.suggestedBudget(now: now), isNotNull);
    await engine.linkSamePayment(kept, copy);
    expect(await engine.suggestedBudget(now: now), isNull);
  });

  test(
    'candidates are the same amount and direction within 7 days, nearest first',
    () async {
      final self = await add(when: at(10));
      final before = await add(when: at(7));
      final after = await add(when: at(11));
      final edge = await add(when: at(17));
      await add(when: at(17, 11));
      await add(rupees: 451, when: at(10));
      await add(direction: 'credit', ledgerClass: 'income', when: at(10));
      final copy = await add(when: at(10));
      await engine.linkSamePayment(before, copy);
      final split = await add(rupees: 100, when: at(10));
      await engine.setSplitShare(
        split,
        splitId: 's1',
        myShare: const Paise(55000),
        splitAmount: const Paise(60000),
      );

      final found = await engine.samePaymentCandidates(self);
      expect(found.map((e) => e.id), [after, before, edge]);
      expect(found[1].copyIds, [copy]);
    },
  );

  test('a cash part is no candidate and cannot be linked', () async {
    final split = await add();
    await engine.setSplitShare(
      split,
      splitId: 's1',
      myShare: const Paise(90000),
      splitAmount: const Paise(90000),
    );
    final cash = (await ledger()).singleWhere((e) => e.cashPartOf == split).id;
    final other = await add();
    expect((await engine.samePaymentCandidates(other)).map((e) => e.id), [
      split,
    ]);
    await expectLater(engine.linkSamePayment(other, cash), throwsArgumentError);
    await expectLater(engine.linkSamePayment(cash, other), throwsArgumentError);
  });

  group('a typed entry stays one through link, undo and delete', () {
    Future<int> typed({bool split = true}) async {
      final id = await engine.addManualExpense(
        amount: const Paise(45000),
        occurredAt: at(8),
        label: 'tea',
      );
      if (split) {
        await engine.setSplitShare(
          id,
          splitId: 's1',
          myShare: const Paise(20000),
        );
      }
      return id;
    }

    Future<List<int>> events(int txnId) async => [
      for (final r in await rowsOf(
        'SELECT event_id FROM txn_events WHERE txn_id = $txnId '
        'ORDER BY event_id',
      ))
        r['event_id']! as int,
    ];

    Future<bool> exists(int txnId) async => (await rowsOf(
      'SELECT 1 FROM transactions WHERE id = $txnId',
    )).isNotEmpty;

    test('when an email joined it before undo', () async {
      await engine.ingest([cardSms(10, 0)]);
      final sms = (await ledger()).single.id;
      final entry = await typed();
      await engine.linkSamePayment(entry, sms);
      await engine.ingestEmails([cardEmail()]);
      expect(await events(entry), hasLength(2));

      await engine.unlinkSamePayment(sms);

      expect(await events(entry), isEmpty);
      expect(await events(sms), hasLength(2));
      await engine.deleteEmailOnlyTransactions();
      expect(await exists(entry), isTrue);
      expect(await spend(), const Paise(65000));
      await engine.clearSplitShare(entry);
      expect(await engine.deleteManualEntry(entry), DeleteEntryResult.deleted);
    });

    test('through a second delete after relinking', () async {
      final entry = await typed();
      final sms = await add(when: at(8));
      final mail = await add(channel: Channel.email, when: at(8));
      await engine.linkSamePayment(entry, sms);
      await engine.linkSamePayment(entry, mail);

      await engine.deleteEmailOnlyTransactions();
      await engine.unlinkAllCopies(entry);
      expect(await events(entry), isEmpty);
      expect(await events(sms), hasLength(2));

      await engine.linkSamePayment(entry, sms);
      await engine.deleteEmailOnlyTransactions();

      expect(await exists(entry), isTrue);
      expect(await spend(), const Paise(20000));
    });

    test('when it is itself a copy of an SMS payment', () async {
      final entry = await typed(split: false);
      final mail = await add(channel: Channel.email, when: at(8));
      await engine.setExcluded(mail, excluded: true);
      expect(await engine.linkSamePayment(entry, mail), (
        keptId: entry,
        copyId: mail,
      ));
      final sms = await add(when: at(8));
      expect(await engine.linkSamePayment(sms, entry), (
        keptId: sms,
        copyId: entry,
      ));

      await engine.deleteEmailOnlyTransactions();
      await engine.deleteEmailOnlyTransactions();

      expect(await exists(entry), isTrue);
      expect(await exists(mail), isFalse);
      await engine.unlinkSamePayment(entry);
      expect(await events(entry), isEmpty);
      expect(await events(sms), hasLength(2));
    });

    test('with two copies and a later message', () async {
      final entry = await typed();
      final a = await add(when: at(8));
      final b = await add(channel: Channel.notification, when: at(8));
      await engine.linkSamePayment(entry, a);
      await engine.linkSamePayment(entry, b);
      await join(entry, Channel.email);
      final all = await events(entry);

      await engine.unlinkSamePayment(a);
      // The later message stays while a copy with a message is linked.
      expect(await events(a), hasLength(1));
      expect(await events(entry), hasLength(2));
      await engine.unlinkSamePayment(b);

      expect(await events(entry), isEmpty);
      expect(await events(b), hasLength(2));
      expect([...await events(a), ...await events(b)]..sort(), all);
    });

    test('when it was a copy while its own link was undone', () async {
      final entry = await typed();
      final mail = await add(channel: Channel.email, when: at(8));
      await engine.linkSamePayment(entry, mail);
      await join(entry, Channel.notification);
      await engine.clearSplitShare(entry);
      final sms = await add(when: at(8));
      await engine.linkSamePayment(sms, entry);

      await engine.unlinkSamePayment(mail);
      await engine.unlinkSamePayment(entry);

      // What joined before it became a copy goes with the copy it had then.
      expect(await events(entry), isEmpty);
      expect(await events(sms), hasLength(1));
      expect(await events(mail), hasLength(2));
    });

    test(
      'when an SMS joined it, which its email copy then stands for',
      () async {
        final entry = await typed();
        final mail = await add(channel: Channel.email, when: at(8));
        await engine.linkSamePayment(entry, mail);
        await join(entry, Channel.sms);
        await join(entry, Channel.email);

        await engine.deleteEmailOnlyTransactions();

        // Without that copy the SMS would be on the typed entry for good.
        expect((await ledger()).single.copyIds, [mail]);
        await engine.unlinkSamePayment(mail);
        expect(await events(entry), isEmpty);
        expect(await events(mail), hasLength(3));
        await engine.deleteEmailOnlyTransactions();
        expect(await exists(mail), isTrue);
        expect(await spend(), const Paise(65000));
      },
    );

    test('undo leaves a joined message with the copy that has some', () async {
      await engine.ingest([cardSms(10, 0)]);
      final sms = (await ledger()).single.id;
      final entry = await typed();
      await engine.linkSamePayment(entry, sms);
      await engine.ingestEmails([cardEmail()]);
      final other = await typed(split: false);
      final before = await state();

      await engine.linkSamePayment(entry, other);
      await engine.unlinkSamePayment(other);

      expect(await state(), before);
      await engine.deleteEmailOnlyTransactions();
      expect(await exists(other), isTrue);
      expect(await spend(), const Paise(65000));
    });

    test('undo of a second SMS leaves a joined message', () async {
      final entry = await typed();
      await engine.linkSamePayment(entry, await add(when: at(8)));
      await join(entry, Channel.email);
      final second = await add(when: at(8, 11));
      final before = await state();

      await engine.linkSamePayment(entry, second);
      await engine.unlinkSamePayment(second);

      expect(await state(), before);
    });

    test('undo of an email gives it no notification of another', () async {
      final entry = await typed();
      await engine.linkSamePayment(entry, await add(when: at(8)));
      await join(entry, Channel.notification);
      final mail = await add(channel: Channel.email, when: at(8));
      final before = await state();

      await engine.linkSamePayment(entry, mail);
      await engine.unlinkSamePayment(mail);

      expect(await state(), before);
      await engine.deleteEmailOnlyTransactions();
      expect(await exists(mail), isFalse);
      expect(await spend(), const Paise(20000));
    });

    test('undo of all gives a hand-added copy no message', () async {
      final entry = await typed();
      final other = await typed(split: false);
      final sms = await add(when: at(8));
      await engine.linkSamePayment(entry, other);
      await engine.linkSamePayment(entry, sms);
      await join(entry, Channel.email);

      await engine.unlinkAllCopies(entry);

      expect(await events(entry), isEmpty);
      expect(await events(other), isEmpty);
      expect(await events(sms), hasLength(2));
      await engine.deleteEmailOnlyTransactions();
      expect(await exists(other), isTrue);
      // The split entry's share, the other entry and the SMS payment.
      expect(await spend(), const Paise(110000));
    });

    test(
      'and a joined message names the bank of the copy it goes to',
      () async {
        final entry = await typed();
        final mail = await add(channel: Channel.email, when: at(8));
        final app = await add(
          channel: Channel.notification,
          bank: 'Google Pay',
          when: at(8),
        );
        await engine.linkSamePayment(entry, mail);
        await join(entry, Channel.sms, bank: 'HDFC');
        await engine.linkSamePayment(entry, app);

        await engine.unlinkAllCopies(entry);

        expect(await events(app), hasLength(2));
        expect((await engine.database.transactionById(app)).bank, 'HDFC');
        expect((await engine.database.transactionById(entry)).bank, 'Manual');
      },
    );

    test('and gives up what its deleted email copy filled', () async {
      final entry = await typed();
      await engine.ingestEmails([
        emailOf(
          body:
              'Rs.450.00 is debited from your HDFC Bank Debit Card ending 1234 '
              'at SWIGGY on 08 Dec, 2026 at 15:30:00.',
          at: at(8, 10, 20),
        ),
      ]);
      final mail = (await ledger()).singleWhere((e) => e.id != entry).id;
      final before = await engine.database.transactionById(entry);
      await engine.linkSamePayment(entry, mail);
      final linked = await engine.database.transactionById(entry);
      expect((linked.bank, linked.accountLast4), ('HDFC', '1234'));

      await engine.deleteEmailOnlyTransactions();

      expect(await engine.database.transactionById(entry), before);
      final reading = StatementReading(
        bankId: 'hdfc',
        accountLast4: '9999',
        from: DateTime.utc(2026, 12, 8),
        to: DateTime.utc(2026, 12, 8),
        rows: [
          StatementRow(
            day: DateTime.utc(2026, 12, 8),
            amount: const Paise(45000),
            direction: Direction.debit,
            balance: const Paise(950000),
            payee: CounterpartyName.tryFrom('SWIGGY'),
            reference: null,
            positionInDay: 0,
          ),
        ],
        unreadable: 0,
      );
      await engine.importStatement(reading, bank: 'HDFC', accountLast4: '9999');
      expect(await spend(), const Paise(20000));
    });

    test('and keeps what another copy also says, until its undo', () async {
      final entry = await typed();
      final before = await snapshot();
      final mail = await add(
        channel: Channel.email,
        when: at(8),
        accountLast4: '1234',
      );
      final sms = await add(when: at(8), accountLast4: '1234');
      await engine.linkSamePayment(entry, mail);
      await engine.linkSamePayment(entry, sms);

      await engine.deleteEmailOnlyTransactions();

      var row = await engine.database.transactionById(entry);
      expect((row.bank, row.accountLast4), ('HDFC', '1234'));
      await engine.unlinkSamePayment(sms);
      row = await engine.database.transactionById(entry);
      expect((row.bank, row.accountLast4), ('Manual', null));
      expect((await snapshot()).first.first, before.first.single);
    });

    test('and so does one it is a copy of', () async {
      final entry = await typed(split: false);
      final mail = await add(
        channel: Channel.email,
        when: at(8),
        accountLast4: '1234',
      );
      await engine.setExcluded(mail, excluded: true);
      await engine.linkSamePayment(entry, mail);
      final top = await typed();
      final before = await engine.database.transactionById(top);
      await engine.linkSamePayment(top, entry);
      expect((await engine.database.transactionById(top)).bank, 'HDFC');

      await engine.deleteEmailOnlyTransactions();

      expect((await ledger()).single.copyIds, [entry]);
      expect(await engine.database.transactionById(top), before);
    });

    test('and keeps the note given to its deleted email copy', () async {
      final entry = await typed();
      final mail = await add(channel: Channel.email, when: at(8));
      final db = engine.database;
      await db
          .into(db.userDecisions)
          .insert(
            UserDecisionsCompanion.insert(
              txnId: mail,
              kind: 'note',
              value: 'dinner',
              decidedAt: at(8),
            ),
          );
      await engine.linkSamePayment(entry, mail);

      await engine.deleteEmailOnlyTransactions();

      expect((await ledger()).single.note, 'dinner');
    });

    test('when it holds an email as the copy of a second SMS', () async {
      final entry = await typed();
      await engine.linkSamePayment(entry, await add(when: at(8)));
      await join(entry, Channel.email);
      await engine.clearSplitShare(entry);
      final second = await add(when: at(8, 11));
      expect(await engine.linkSamePayment(second, entry), (
        keptId: second,
        copyId: entry,
      ));

      await engine.deleteEmailOnlyTransactions();

      expect(await exists(entry), isTrue);
      expect((await ledger()).single.directCopyIds, [entry]);
    });

    test('and two of them stay linked when their email goes', () async {
      final entry = await typed();
      final other = await typed(split: false);
      await engine.linkSamePayment(entry, other);
      await engine.linkSamePayment(
        entry,
        await add(channel: Channel.email, when: at(8)),
      );

      await engine.deleteEmailOnlyTransactions();

      expect((await ledger()).single.copyIds, [other]);
      expect(await events(entry), isEmpty);
      expect(await spend(), const Paise(20000));
    });

    test('and two copies of an email stay one payment', () async {
      final mail = await add(channel: Channel.email);
      final entry = await typed(split: false);
      final other = await typed(split: false);
      await engine.linkSamePayment(mail, entry);
      await engine.linkSamePayment(mail, other);

      await engine.deleteEmailOnlyTransactions();

      final only = (await ledger()).single;
      expect({only.id, ...only.copyIds}, {entry, other});
      expect(await spend(), const Paise(45000));
      await engine.unlinkAllCopies(only.id);
      expect(await ledger(), hasLength(2));
    });

    test('and takes the bank with it only once no copy holds it', () async {
      final (a, b) = await twice();
      final entry = await typed();
      await engine.linkSamePayment(entry, a);
      await engine.linkSamePayment(entry, b);
      Future<String> bank() async =>
          (await engine.database.transactionById(entry)).bank;

      await engine.unlinkSamePayment(a);
      expect(await bank(), 'HDFC');
      await engine.unlinkSamePayment(b);
      expect(await bank(), 'Manual');
    });
  });

  test('undo of one copy leaves what the other fills', () async {
    final kept = await add();
    final before = await snapshot();
    final tea = await add(counterparty: 'TEA');
    final swiggy = await add(counterparty: 'SWIGGY');
    await engine.linkSamePayment(kept, tea);
    await engine.linkSamePayment(kept, swiggy);

    await engine.unlinkSamePayment(tea);

    expect((await entry(kept)).counterparty, 'SWIGGY');
    await engine.unlinkSamePayment(swiggy);
    expect((await snapshot()).first.first, before.first.single);
  });

  test('undo keeps a bank a message on the kept row names', () async {
    await engine.balanceGaps(now: DateTime.utc(2026, 12));
    IncomingSms canara(String kind, int rupees, int balance, DateTime when) =>
        smsOf(
          'An amount of INR $rupees.00 has been $kind to your account XXX111 '
          'on ${when.day.toString().padLeft(2, '0')}/12/2026. Total Avail.bal '
          'INR $balance.00.- Canara Bank',
          when,
          sender: 'VM-CANBNK',
        );
    await engine.ingest([canara('CREDITED', 10000, 10000, at(5))]);
    await engine.ingestNotifications([
      notificationOf(text: 'You paid ₹500.00 to SWIGGY', at: at(6, 9)),
    ]);
    final app = (await ledger())
        .singleWhere((e) => e.channels.contains(Channel.notification))
        .id;
    await engine.ingestEmails([
      emailOf(
        from: 'canarabank@canarabank.com',
        body:
            'Dear Customer, Thanking you for banking with Canara Bank. An '
            'amount of INR 500.00 has been DEBITED on 06/12/26 from your '
            'account XXX111 to NAME with UPI Ref No.:123456789012.',
        at: at(6, 20),
      ),
    ]);
    final mail = (await ledger())
        .singleWhere((e) => e.channels.contains(Channel.email))
        .id;
    expect(mail, isNot(app));
    await engine.linkSamePayment(app, mail);
    await engine.ingest([canara('DEBITED', 500, 9500, at(6, 9, 5))]);
    expect((await entry(app)).channels, contains(Channel.sms));

    await engine.unlinkSamePayment(mail);

    expect((await engine.database.transactionById(app)).bank, 'Canara');
    expect(await engine.balanceGaps(now: at(13)), isEmpty);
  });

  test('a typed entry whose email copy went is in no balance check', () async {
    await engine.balanceGaps(now: DateTime.utc(2026, 12));
    IncomingSms canara(String kind, int rupees, int balance, DateTime when) =>
        smsOf(
          'An amount of INR $rupees.00 has been $kind to your account XXX111 '
          'on ${when.day.toString().padLeft(2, '0')}/12/2026. Total Avail.bal '
          'INR $balance.00.- Canara Bank',
          when,
          sender: 'VM-CANBNK',
        );
    await engine.ingest([canara('CREDITED', 10000, 10000, at(5))]);
    await engine.ingestEmails([
      emailOf(
        from: 'canarabank@canarabank.com',
        body:
            'Dear Customer, Thanking you for banking with Canara Bank. An '
            'amount of INR 500.00 has been DEBITED on 06/12/26 from your '
            'account XXX111 to NAME with UPI Ref No.:123456789012.',
        at: at(6, 10),
      ),
    ]);
    final mail = (await ledger())
        .singleWhere((e) => e.channels.contains(Channel.email))
        .id;
    final entry = await engine.addManualExpense(
      amount: const Paise(50000),
      occurredAt: at(6, 9),
      label: 'tea',
    );
    await engine.setSplitShare(entry, splitId: 's1', myShare: const Paise(1));
    await engine.linkSamePayment(entry, mail);

    await engine.deleteEmailOnlyTransactions();
    await engine.ingest([canara('DEBITED', 500, 9500, at(6, 10, 5))]);

    expect(await engine.balanceGaps(now: at(13)), isEmpty);
  });

  group('deleting email-only payments', () {
    Future<int> typed() => engine.addManualExpense(
      amount: const Paise(45000),
      occurredAt: at(5),
      label: 'tea',
    );

    Future<List<Object?>> ids() async => [
      for (final r in await rowsOf('SELECT id FROM transactions')) r['id'],
    ];

    test('keeps a typed entry that is a copy of an email', () async {
      final entry = await typed();
      final mail = await add(channel: Channel.email);
      // Marked "not a payment", the typed entry is the copy.
      await engine.setExcluded(entry, excluded: true);
      expect(await engine.linkSamePayment(entry, mail), (
        keptId: mail,
        copyId: entry,
      ));

      expect(await engine.deleteEmailOnlyTransactions(), 1);

      expect(await ids(), [entry]);
    });

    test(
      'keeps a typed entry that took the messages of email copies',
      () async {
        final entry = await typed();
        await engine.setSplitShare(
          entry,
          splitId: 's1',
          myShare: const Paise(1),
        );
        final mail = await add(channel: Channel.email);
        final again = await add(channel: Channel.email);
        // A chain: `again` is a copy of `mail`, which is a copy of the entry.
        await engine.linkSamePayment(mail, again);
        expect(await engine.linkSamePayment(mail, entry), (
          keptId: entry,
          copyId: mail,
        ));

        // Both were hidden: the ledger listed neither.
        expect(await engine.deleteEmailOnlyTransactions(), 0);

        expect(await ids(), [entry]);
        expect(await rowsOf('SELECT 1 FROM txn_events'), isEmpty);
      },
    );

    Future<List<Object?>> channels(int txnId) async => [
      for (final r in await rowsOf(
        'SELECT e.channel FROM txn_events l JOIN source_events e '
        'ON e.id = l.event_id WHERE l.txn_id = $txnId ORDER BY e.id',
      ))
        r['channel'],
    ];

    test('drops an email copy of an SMS payment for good', () async {
      final sms = await add();
      final mail = await add(channel: Channel.email);
      await engine.linkSamePayment(sms, mail);

      expect(await engine.deleteEmailOnlyTransactions(), 0);

      expect(await ids(), [sms]);
      expect((await ledger()).single.copyIds, isEmpty);
      // As for an email the app joined to the SMS itself.
      expect(await channels(sms), ['sms', 'email']);
      await expectLater(engine.unlinkSamePayment(mail), throwsArgumentError);
      await expectLater(engine.unlinkAllCopies(sms), throwsArgumentError);
      expect(await spend(), const Paise(45000));
    });

    test('keeps a copy with an SMS of its own', () async {
      final sms = await add();
      final other = await add();
      await engine.linkSamePayment(sms, other);

      await engine.deleteEmailOnlyTransactions();

      expect((await ledger()).single.copyIds, [other]);
    });

    test('keeps a typed entry under a dropped email copy, hidden', () async {
      final entry = await typed();
      final mail = await add(channel: Channel.email);
      final sms = await add();
      await engine.linkSamePayment(mail, entry);
      await engine.linkSamePayment(sms, mail);

      await engine.deleteEmailOnlyTransactions();

      expect(await ids(), [entry, sms]);
      expect((await ledger()).single.directCopyIds, [entry]);
      expect(await spend(), const Paise(45000));
      await engine.unlinkAllCopies(sms);
      expect(await ledger(), hasLength(2));
    });

    test('keeps a typed entry that is itself a copy', () async {
      final entry = await typed();
      await engine.setSplitShare(entry, splitId: 's1', myShare: const Paise(1));
      final mail = await add(channel: Channel.email);
      await engine.linkSamePayment(entry, mail);
      await engine.clearSplitShare(entry);
      final sms = await add();
      await engine.linkSamePayment(sms, entry);

      await engine.deleteEmailOnlyTransactions();

      expect(await ids(), [entry, sms]);
      expect((await ledger()).single.directCopyIds, [entry]);
    });

    test('keeps a typed entry that a later email joined', () async {
      final entry = await typed();
      await engine.setSplitShare(entry, splitId: 's1', myShare: const Paise(1));
      await engine.linkSamePayment(entry, await add(channel: Channel.email));
      await engine.linkSamePayment(entry, await add(channel: Channel.email));
      await join(entry, Channel.email);

      await engine.deleteEmailOnlyTransactions();

      expect(await ids(), [entry]);
      expect(await rowsOf('SELECT 1 FROM txn_events'), isEmpty);
    });
  });

  group('a message that comes after the link', () {
    const gpay = 'com.google.android.apps.nbu.paisa.user';
    const icici = 'com.csam.icici.bank.imobile';
    const phonePe = 'com.phonepe.app';
    final start = DateTime.utc(2026, 12, 23, 10);
    var mails = 0;

    Future<int> added(Future<Object?> Function() message) async {
      final before = {for (final e in await ledger()) e.id};
      await message();
      return (await ledger()).singleWhere((e) => !before.contains(e.id)).id;
    }

    Future<int> notify(String package, String text, {int seconds = 0}) => added(
      () => engine.ingestNotifications([
        notificationOf(
          key: '$package$seconds',
          package: package,
          text: text,
          at: start.add(Duration(seconds: seconds)),
        ),
      ]),
    );

    Future<void> sms(
      String body, {
      int seconds = 60,
      String sender = 'AD-HDFCBK',
    }) => engine.ingest([
      smsOf(body, start.add(Duration(seconds: seconds)), sender: sender),
    ]);

    Future<void> mail(
      String body, {
      int seconds = 90,
      String from = 'alerts@hdfcbank.net',
    }) => engine.ingestEmails([
      emailOf(
        id: 'late${mails++}',
        from: from,
        body: body,
        at: start.add(Duration(seconds: seconds)),
      ),
    ]);

    String smsTo(String payee, {String account = 'XX1234'}) =>
        'Rs 45.00 debited from a/c $account to $payee.';
    String mailTo(String payee, {String account = 'XX1234'}) =>
        'Rs 45.00 debited from account $account to $payee on 23-12-2026.';

    /// A typed entry of 45 rupees, 40 of them the user's.
    Future<int> typed() async {
      final id = await engine.addManualExpense(
        amount: const Paise(4500),
        occurredAt: start,
        label: 'tea',
      );
      await engine.setSplitShare(id, splitId: 's1', myShare: const Paise(4000));
      return id;
    }

    Future<int> import(String account, {String bank = 'HDFC', String? payee}) =>
        engine.importStatement(
          StatementReading(
            bankId: bank.toLowerCase(),
            accountLast4: account,
            from: DateTime.utc(2026, 12, 23),
            to: DateTime.utc(2026, 12, 23),
            rows: [
              StatementRow(
                day: DateTime.utc(2026, 12, 23),
                amount: const Paise(4500),
                direction: Direction.debit,
                balance: const Paise(100000),
                payee: payee == null ? null : CounterpartyName.tryFrom(payee),
                reference: null,
                positionInDay: 0,
              ),
            ],
            unreadable: 0,
          ),
          bank: bank,
          accountLast4: account,
        );

    Future<TxnRow> row(int id) => engine.database.transactionById(id);
    Future<(String, String?)> accountOf(int id) async {
      final r = await row(id);
      return (r.bank, r.accountLast4);
    }

    group('joins a typed entry kept over a payment app\'s alert:', () {
      late int entry;
      setUp(() async {
        entry = await typed();
        final app = await notify(gpay, 'You paid ₹45.00 to Asha Rao');
        await engine.linkSamePayment(entry, app);
      });

      test('an SMS, then its email', () async {
        await sms(smsTo('Asha Rao'));
        expect(await spend(), const Paise(4000));
        await mail(mailTo('Asha Rao'));
        expect(await spend(), const Paise(4000));
        expect((await ledger()).single.id, entry);
      });

      test('an email, but not one of another account later', () async {
        await mail(mailTo('Asha Rao'));
        expect(await spend(), const Paise(4000));
        await sms(smsTo('Asha Rao', account: 'XX9876'), seconds: 120);
        expect(await spend(), const Paise(8500));
      });
    });

    test('is a payment of its own when it is to someone else', () async {
      final entry = await typed();
      final app = await notify(gpay, 'You paid ₹45.00 to asha.rao@okaxis');
      await engine.linkSamePayment(entry, app);
      await sms(smsTo('ravi.kumar@ybl'));
      expect(await spend(), const Paise(8500));
    });

    test('joins a possible twin linked to its payment', () async {
      await notify(gpay, 'You paid ₹45.00 to Asha Rao');
      final app = (await ledger()).single.id;
      final twin = await notify(
        icici,
        '₹45.00 debited from your account to Sharma Tea',
        seconds: 20,
      );
      expect((await entry(twin)).ledgerClass, LedgerClass.needsReview);
      expect((await engine.linkSamePayment(twin, app))!.keptId, twin);

      await sms(smsTo('Asha Rao'));

      expect((await ledger()).single.id, twin);
      expect(await spend(), const Paise(4500));
    });

    test('joins by the account of the copy, with its bank', () async {
      final alert = await notify(
        icici,
        '₹45.00 debited from your account to Sharma Tea',
      );
      final bank = await added(() => sms(smsTo('Asha Rao')));
      expect((await engine.linkSamePayment(alert, bank))!.keptId, alert);

      await mail(mailTo('Asha Rao'));

      expect((await ledger()).single.id, alert);
      expect(await spend(), const Paise(4500));
      expect(await accountOf(alert), ('HDFC', '1234'));
      await engine.unlinkSamePayment(bank);
      expect(await accountOf(alert), ('HDFC', '1234'));
    });

    test('leaves a kept payment its own account', () async {
      await sms(smsTo('Asha Rao', account: 'XX111'), seconds: 0);
      final kept = (await ledger()).single.id;
      final copy = await added(
        () => sms(
          'Rs 45.00 debited from a/c XX2222 to Asha Rao. SBI',
          sender: 'AD-SBIUPI',
        ),
      );
      expect((await engine.linkSamePayment(kept, copy))!.keptId, kept);

      await mail(
        mailTo('Asha Rao', account: 'XX2222'),
        from: 'alerts@alerts.sbi.bank.in',
      );

      expect((await ledger()).single.id, kept);
      expect(await accountOf(kept), ('HDFC', '111'));
    });

    test('is a payment of its own when its reference is another', () async {
      await sms('${smsTo('Asha Rao')} UPI Ref 634512345678', seconds: 0);
      final kept = (await ledger()).single.id;
      final app = await notify(phonePe, 'Paid ₹45 to Asha Rao', seconds: 1200);
      expect((await engine.linkSamePayment(kept, app))!.keptId, kept);

      await mail('${mailTo('Asha Rao')} UPI Ref 634512345679', seconds: 1230);

      expect(await spend(), const Paise(9000));
    });

    test('goes to the nearer of two linked payments', () async {
      final kept = <int>[];
      for (final (i, seconds) in [0, 300].indexed) {
        final id = await engine.addManualExpense(
          amount: const Paise(4500),
          occurredAt: start.add(Duration(seconds: seconds)),
          label: 'tea $i',
        );
        final app = await notify(
          gpay,
          'You paid ₹45.00 to Asha Rao',
          seconds: seconds,
        );
        await engine.setSplitShare(
          id,
          splitId: 's$i',
          myShare: const Paise(4000),
        );
        expect((await engine.linkSamePayment(id, app))!.keptId, id);
        kept.add(id);
      }

      await sms(smsTo('Asha Rao'), seconds: 310);

      expect((await entry(kept.last)).channels, contains(Channel.sms));
      expect(await spend(), const Paise(8000));
    });

    group('joins by another SMS of the bank linked under an alert:', () {
      const canara = 'VM-CANBNK';
      const bare =
          'An amount of INR 45.00 has been DEBITED to your account XXX111 on '
          '23/12/2026. Total Avail.bal INR 2,703.13.. Dial 1930 to report '
          'cyber fraud- Canara Bank';
      const detailed =
          'Rs.45.00 paid thru A/C XX2111 on 23-12-26 15:50:20 to ASHA RAO, '
          'UPI Ref 634512345678. If not done, SMS BLOCKUPI to 9000000000.'
          '-Canara Bank';

      for (final (name, first, second) in [
        ('the full one', bare, detailed),
        ('the bare one', detailed, bare),
      ]) {
        test('$name of two', () async {
          final alert = await notify(
            icici,
            '₹45.00 debited from your account to Sharma Tea',
          );
          final bank = await added(
            // Too late for the two to be read as one payment.
            () => sms(first, seconds: 1200, sender: canara),
          );
          expect((await engine.linkSamePayment(alert, bank))!.keptId, alert);

          await sms(second, seconds: 1230, sender: canara);

          expect((await ledger()).single.id, alert);
          expect(await spend(), const Paise(4500));
        });
      }

      test('one a template reads', () async {
        final entry = await typed();
        final guess = await added(
          () => sms('Rs 45.00 paid to SWIGGY from A/c XX1234 on 23-12-26'),
        );
        expect((await storedTemplateIds(engine)).map(isGenericTemplateId), [
          true,
        ]);
        final before = await row(entry);
        await engine.linkSamePayment(entry, guess);

        await sms(
          'Rs.45 spent on HDFC Bank Card x1234 at SWIGGY on '
          '2026-12-23:15:31:20.',
          seconds: 80,
        );

        expect((await ledger()).single.id, entry);
        expect(await spend(), const Paise(4000));
        await engine.unlinkSamePayment(guess);
        expect(await row(entry), before);
      });
    });

    test('is held when only a rescan can tell whose it is', () async {
      final message = smsOf(smsTo('Asha Rao'), start);
      await engine.ingest([message]);
      final guess = (await ledger()).single.id;
      // An older bundle did not know the bank of this sender.
      for (final table in ['source_events', 'transactions']) {
        await engine.database.customStatement(
          "UPDATE $table SET bank = 'HDFCBK'",
        );
      }
      await engine.database.customStatement(
        "UPDATE transactions SET ledger_class = 'needsReview'",
      );
      final alert = await notify(
        icici,
        '₹45.00 debited from your account to Sharma Tea',
      );
      final other = await added(() => mail(mailTo('Asha Rao')));
      expect((await engine.linkSamePayment(alert, other))!.keptId, alert);

      await engine.rescan(FakeArchive([(id: 1, sms: message)])).drain<void>();

      expect((await row(guess)).bank, 'HDFC');
      expect(await spend(), const Paise(4500));
    });

    group('and joined a typed entry goes back with undo:', () {
      late int entry;
      late int alert;
      late TxnRow before;
      setUp(() async {
        entry = await typed();
        alert = await notify(
          icici,
          '₹45.00 debited from your account to Asha Rao',
        );
        before = await row(entry);
        await engine.linkSamePayment(entry, alert);
        expect((await row(entry)).bank, 'ICICI');
      });

      Future<void> expectUndone() async {
        expect(await accountOf(entry), ('HDFC', '1234'));
        expect((await row(entry)).counterparty, 'tea');
        expect((await row(entry)).occurredAt, before.occurredAt);

        await engine.unlinkSamePayment(alert);

        expect(await row(entry), before);
        expect(await accountOf(alert), ('HDFC', '1234'));
        expect(await spend(), const Paise(8500));
        expect(await import('1234'), 0);
      }

      test('an SMS', () async {
        await sms(smsTo('Asha Rao'));
        await expectUndone();
      });

      test('a statement line', () async {
        expect(await import('1234', payee: 'Asha Rao'), 0);
        await expectUndone();
      });

      test('an SMS, with the copy left of two', () async {
        final app = await notify(
          gpay,
          'You paid ₹45.00 to Asha R',
          seconds: 1200,
        );
        await engine.linkSamePayment(entry, app);
        await sms(smsTo('Asha Rao'));

        await engine.unlinkSamePayment(alert);
        expect(await accountOf(entry), ('HDFC', '1234'));
        expect(await accountOf(alert), ('ICICI', null));
        await engine.unlinkSamePayment(app);

        expect(await row(entry), before);
        expect(await accountOf(app), ('HDFC', '1234'));
      });
    });

    test('is held beside a payment as without the link', () async {
      final entry = await typed();
      final app = await notify(gpay, 'You paid ₹45.00 to Sharma Tea');
      await engine.linkSamePayment(entry, app);

      await notify(
        icici,
        '₹45.00 debited from your account to Asha Rao',
        seconds: 60,
      );

      expect(await spend(), const Paise(4000));
      Future<Object?> reason() async => (await rowsOf(
        'SELECT reason FROM source_events ORDER BY id',
      )).last['reason'];
      expect(await reason(), 'twin:$entry');
      // No message tells of the entry then: it is held beside the alert.
      await engine.unlinkSamePayment(app);
      expect(await reason(), 'twin:$app');
    });

    test('is held beside the SMS that joined a linked payment', () async {
      final entry = await typed();
      final alert = await notify(
        icici,
        '₹45.00 debited from your account to Asha Rao',
      );
      await engine.linkSamePayment(entry, alert);
      await sms(smsTo('Asha Rao'), seconds: 600);
      expect((await ledger()).single.id, entry);

      await notify(phonePe, 'Paid ₹45 to Asha Rao', seconds: 420);

      expect(await spend(), const Paise(4000));
    });

    test('joins the linked payment, not an alert held beside it', () async {
      final entry = await typed();
      final app = await notify(gpay, 'You paid ₹45.00 to Asha Rao');
      await engine.linkSamePayment(entry, app);
      final held = await notify(phonePe, 'Paid ₹45', seconds: 180);
      expect((await row(held)).ledgerClass, 'needsReview');

      await sms(smsTo('Asha Rao'), seconds: 200);

      expect((await row(held)).ledgerClass, 'needsReview');
      expect(await spend(), const Paise(4000));
    });

    test('and says a hint gives it to the copy it goes back with', () async {
      Future<int> credit(String package, int seconds) => notify(
        package,
        'You received ₹45.00 from Asha Rao',
        seconds: seconds,
      );
      for (final swapped in [false, true]) {
        final entry = await engine.addManualIncome(
          amount: const Paise(4500),
          occurredAt: start,
          label: 'back',
        );
        await engine.setSettlementLink(
          entry,
          settlementId: 'x1',
          settled: const Paise(100),
        );
        final before = await row(entry);
        final apps = [await credit(gpay, 0), await credit(phonePe, 1200)];
        for (final app in apps) {
          expect((await engine.linkSamePayment(entry, app))!.keptId, entry);
        }
        await sms('Interest of Rs.45.00 credited to your HDFC Bank A/c XX1234');
        expect((await row(entry)).creditHint, 'interest');

        final [first, last] = swapped ? [...apps.reversed] : apps;
        await engine.unlinkSamePayment(first);
        expect((await row(entry)).creditHint, 'interest');
        expect((await row(first)).creditHint, isNull);
        await engine.unlinkSamePayment(last);

        expect(await row(entry), before);
        expect((await row(last)).creditHint, 'interest');
        await engine.close();
        engine = await openTestEngine();
      }
    });

    for (final (name, first, app, second) in [
      ('SMS', gpay, null, null),
      ('alerts', phonePe, icici, icici),
    ]) {
      test(
        'leaves an alert that two $name were linked to and undone',
        () async {
          final alert = await notify(first, 'You paid ₹45.00 to Asha Rao');
          final before = await row(alert);
          final copies = [
            for (final at in [1200, 2400])
              app == null
                  ? await added(() => sms(smsTo('Asha Rao'), seconds: at))
                  : await notify(
                      second!,
                      '₹45.00 debited from your account to Asha Rao',
                      seconds: at,
                    ),
          ];
          for (final copy in copies) {
            expect((await engine.linkSamePayment(alert, copy))!.keptId, alert);
          }
          for (final copy in copies) {
            await engine.unlinkSamePayment(copy);
          }

          expect(await row(alert), before);
          if (app == null) expect(await import('7777'), 0);
        },
      );
    }

    test('leaves a payment what no message of its own says', () async {
      await sms('Rs 45.00 debited from a/c XX1234.', seconds: 0);
      final kept = (await ledger()).single.id;
      final before = await row(kept);
      final entry = await engine.addManualExpense(
        amount: const Paise(4500),
        occurredAt: start,
        label: 'tea',
      );
      final copies = [
        for (final at in [1200, 2400])
          await added(() => sms(smsTo('Asha Rao'), seconds: at)),
      ];
      // The typed entry is kept over the second, so its row never says "Asha".
      await engine.setSplitShare(entry, splitId: 's1', myShare: const Paise(1));
      await engine.linkSamePayment(entry, copies.last);
      await engine.clearSplitShare(entry);
      expect((await engine.linkSamePayment(kept, copies.first))!.keptId, kept);
      expect((await engine.linkSamePayment(kept, entry))!.keptId, kept);
      expect((await row(kept)).counterparty, 'Asha Rao');

      await engine.unlinkSamePayment(copies.first);
      await engine.unlinkSamePayment(entry);

      expect(await row(kept), before);
    });

    test('releases an alert held beside a payment linked since', () async {
      Future<void> play({required bool linked}) async {
        await notify(gpay, 'You paid ₹45.00 to Asha Rao');
        final app = (await ledger()).single.id;
        final held = await notify(
          icici,
          '₹45.00 debited from your account to Sharma Tea',
          seconds: 20,
        );
        expect((await entry(held)).ledgerClass, LedgerClass.needsReview);
        if (linked) {
          final other = await notify(
            phonePe,
            'Paid ₹45 to Asha Rao',
            seconds: 180,
          );
          expect((await engine.linkSamePayment(other, app))!.keptId, other);
        }
        await sms(smsTo('Asha Rao'));
        expect((await entry(held)).ledgerClass, LedgerClass.spend);
        expect(await spend(), const Paise(9000));
      }

      await play(linked: false);
      await engine.close();
      engine = await openTestEngine();
      await play(linked: true);
    });

    test('is read by its own account when a statement comes', () async {
      final entry = await typed();
      final canara = await add(
        when: start,
        rupees: 45,
        bank: 'Canara',
        accountLast4: '333',
      );
      final card = await added(
        () => sms(
          'Rs.45 spent on HDFC Bank Card x9999 at SWIGGY on '
          '2026-12-23:15:31:00.',
        ),
      );
      await engine.linkSamePayment(entry, card);
      await engine.linkSamePayment(entry, canara);

      await mail(
        'Rs.45.00 is debited from your HDFC Bank Debit Card ending 9999 '
        'at SWIGGY on 23 Dec, 2026 at 15:31:00.',
      );
      expect((await ledger()).single.id, entry);

      expect(await import('7777'), 0);
      expect(await spend(), const Paise(4000));
      expect(await import('777', bank: 'Canara'), 1);
    });
  });

  /// Empties the ledger. Opening one again takes longer than a seed's steps.
  Future<void> empty() async {
    final db = engine.database;
    for (final table in [
      for (final t in db.allTables) t.actualTableName,
      'sqlite_sequence',
    ]) {
      await db.customStatement('DELETE FROM $table');
    }
  }

  /// Plays a random alert and 1 to 3 later messages of its amount twice, alone
  /// and linked under a typed entry, and checks that the link never makes more
  /// payments count.
  Future<void> compare(Random random, List<String> steps) async {
    T pick<T>(List<T> from) => from[random.nextInt(from.length)];
    final start = DateTime.utc(2026, 12, 23, 10);
    final messages = <Future<void> Function()>[];
    for (var i = 1 + 1 + random.nextInt(3); i > 0; i--) {
      final n = messages.length;
      final minute = n == 0 ? 0 : random.nextInt(24);
      final when = start.add(Duration(minutes: minute, seconds: n));
      final payee = pick(['Asha Rao', 'Sharma Tea', 'Ravi Kumar', '']);
      final to = payee.isEmpty ? '' : ' to $payee';
      final (bank, account, sender, from) = pick([
        ('HDFC', '1234', 'AD-HDFCBK', 'alerts@hdfcbank.net'),
        ('SBI', '9876', 'AD-SBIUPI', 'alerts@alerts.sbi.bank.in'),
      ]);
      final kind = pick(['gpay', 'phonepe', 'icici', 'hdfc', 'sms', 'email']);
      steps.add('$kind$to at $minute min of $bank');
      Future<void> notify(String package, String text) =>
          engine.ingestNotifications([
            notificationOf(key: 'c$n', package: package, text: text, at: when),
          ]);
      messages.add(
        () => switch (kind) {
          'gpay' => notify(
            'com.google.android.apps.nbu.paisa.user',
            'You paid ₹45.00$to',
          ),
          'phonepe' => notify('com.phonepe.app', 'Paid ₹45$to'),
          'icici' => notify(
            'com.csam.icici.bank.imobile',
            '₹45.00 debited from your account$to',
          ),
          'hdfc' => notify(
            'com.hdfcbank.android.now',
            '₹45.00 debited from A/c XX1234$to via UPI',
          ),
          'sms' => engine.ingest([
            smsOf(
              'Rs 45.00 debited from a/c XX$account$to.',
              when,
              sender: sender,
            ),
          ]),
          _ => engine.ingestEmails([
            emailOf(
              id: 'c$n',
              from: from,
              body:
                  'Rs 45.00 debited from account XX$account$to on 23-12-2026.',
              at: when,
            ),
          ]),
        },
      );
    }

    Future<({int count, bool firstIsTwin})?> run({required bool linked}) async {
      await empty();
      await messages.first();
      final first = (await ledger()).single.id;
      // One that waits for the user counts once linked, whatever comes later.
      if ((await spend()).value == 0) return null;
      if (linked) {
        final entry = await engine.addManualExpense(
          amount: const Paise(4500),
          occurredAt: start,
          label: 'tea',
        );
        await engine.setSplitShare(
          entry,
          splitId: 's1',
          myShare: const Paise(4000),
        );
        expect((await engine.linkSamePayment(entry, first))!.keptId, entry);
      }
      for (final message in messages.skip(1)) {
        await message();
      }
      final row = await engine.database.transactionById(first);
      return (
        // The split one counts for less.
        count: ((await spend()).value / 4500).ceil(),
        firstIsTwin: row.ledgerClass == LedgerClass.needsReview.name,
      );
    }

    final alone = await run(linked: false);
    if (alone == null) return;
    // Linking confirms the first alert, so it is no possible twin any more.
    final confirmed = alone.firstIsTwin ? 1 : 0;
    expect(
      (await run(linked: true))!.count,
      lessThanOrEqualTo(alone.count + confirmed),
    );
  }

  final banks = banksOf(Parser(loadBundle()));

  /// Plays one random sequence on an empty ledger, writing to [steps] what it
  /// does, and checks after every step what must hold whatever the user did.
  Future<void> play(Random random, List<String> steps) async {
    T pick<T>(List<T> from) => from[random.nextInt(from.length)];
    Future<Map<int, int>> holders() async => {
      for (final r in await rowsOf('SELECT txn_id, event_id FROM txn_events'))
        r['event_id']! as int: r['txn_id']! as int,
    };
    Future<Map<int, int>> links() async => {
      for (final r in await rowsOf(
        "SELECT txn_id, json_extract(value, '\$.kept') AS kept "
        "FROM user_decisions WHERE kind = 'samePayment'",
      ))
        r['txn_id']! as int: r['kept']! as int,
    };
    int root(Map<int, int> links, int id) =>
        links[id] == null ? id : root(links, links[id]!);
    Future<Set<int>> rowIds() async => {
      for (final r in await rowsOf('SELECT id FROM transactions'))
        r['id']! as int,
    };

    // The bank and account each typed entry was added with.
    final typed = <int, (String, String?)>{};
    final split = <int>{};
    final emailRows = <int>{};
    // What the steps should have made of it, kept apart from the engine's own
    // links: the kept payment of each copy.
    final linked = <int, int>{};
    // The payment each message made. One that joined later has none.
    final made = <int, int>{};
    final emails = <int>{};
    final joined = <int>{};
    final inbox = <({int id, IncomingSms? sms})>[];
    // Each payment as it was added, and the message that made it.
    final added = <int, (TxnRow, Set<int>)>{};

    for (var i = 2 + random.nextInt(4); i > 0; i--) {
      final kind = random.nextInt(5);
      final int id;
      if (kind < 2) {
        final (bank, account) = random.nextInt(4) == 0
            ? ('HDFC', '1234')
            : ('Manual', null);
        id = await engine.addManualExpense(
          amount: const Paise(45000),
          occurredAt: at(8),
          label: 'tea',
          bank: bank,
          accountLast4: account,
        );
        typed[id] = (bank, account);
        if (kind == 0) {
          split.add(id);
          await engine.setSplitShare(
            id,
            splitId: 's$id',
            myShare: const Paise(20000),
          );
        }
      } else {
        final before = await holders();
        if (kind == 2) {
          // Hours apart, so no two are read as one payment.
          final sms = cardSms(2 * inbox.length + 1, 0);
          inbox.add((id: inbox.length + 1, sms: sms));
          await engine.ingest([sms]);
        } else if (kind == 3) {
          await add(
            channel: Channel.email,
            // Days from the SMS, which would join it.
            when: at(4),
            accountLast4: pick([null, '1234', '9999']),
          );
        } else {
          await add(
            channel: Channel.notification,
            bank: 'Google Pay',
            when: at(8),
          );
        }
        final MapEntry(key: event, value: row) = (await holders()).entries
            .singleWhere((e) => !before.containsKey(e.key));
        id = row;
        made[event] = row;
        if (kind == 3) {
          emails.add(event);
          emailRows.add(id);
        }
      }
      if (random.nextInt(8) == 0) {
        await engine.setExcluded(id, excluded: true);
      }
      added[id] = (
        await engine.database.transactionById(id),
        {...(await holders()).keys.where((e) => made[e] == id)},
      );
      // Not drawn from [random], so a seed still plays the same steps.
      if (id.isOdd) await engine.setCategory(id, 'transport/auto');
      final what = ['split', 'typed', 'sms', 'email', 'notification'][kind];
      steps.add('$id is $what');
    }

    bool isUnder(int id, int top) =>
        id == top || linked[id] != null && isUnder(linked[id]!, top);

    Future<void> check() async {
      final copies = await links();
      final held = await holders();
      final rows = await rowIds();
      final shown = await ledger();
      expect(copies, linked, reason: 'links');
      expect(
        {for (final e in shown) e.id},
        rows.difference({...linked.keys}),
        reason: 'every row is shown or linked',
      );
      expect(rows, containsAll(typed.keys), reason: 'typed entries stay');
      for (final id in split) {
        expect(await decision(id, 'splitShare'), isNotNull, reason: 'split');
      }
      expect(
        held,
        hasLength((await rowsOf('SELECT 1 FROM txn_events')).length),
        reason: 'one payment per message',
      );
      expect(
        held.keys,
        containsAll({...made.keys, ...joined}),
        reason: 'no message is lost',
      );
      expect(
        held.values,
        isNot(contains(isIn({...typed.keys}.difference({...linked.values})))),
        reason: 'a typed entry with no copy holds no message',
      );
      for (final MapEntry(key: event, value: row) in made.entries) {
        expect(held[event], root(linked, row), reason: 'message $event');
      }
      final counted = shown.where((e) => !e.excluded).map((e) => e.id);
      expect(
        (await spend()).value,
        counted.fold(
          0,
          (sum, id) => sum + (split.contains(id) ? 20000 : 45000),
        ),
        reason: 'total',
      );
      // Without a copy that has messages, only another typed entry can have
      // told a typed one its bank and account.
      for (final MapEntry(key: id, value: (bank, account)) in typed.entries) {
        final under = [
          for (final copy in linked.keys)
            if (copy != id && isUnder(copy, id)) copy,
        ];
        if (!under.every(typed.containsKey)) continue;
        final row = await engine.database.transactionById(id);
        final others = [for (final copy in under) typed[copy]!];
        expect(row.counterparty, 'tea', reason: 'label of $id');
        expect(
          row.bank,
          isIn([bank, if (bank == 'Manual') ...others.map((o) => o.$1)]),
          reason: 'bank of $id',
        );
        expect(
          row.accountLast4,
          isIn([account, if (account == null) ...others.map((o) => o.$2)]),
          reason: 'account of $id',
        );
      }
    }

    await check();
    for (var i = 4 + random.nextInt(5); i > 0; i--) {
      final copies = await links();
      final held = await holders();
      final shown = [for (final e in await ledger()) e.id]..sort();
      switch (random.nextInt(11)) {
        case < 4 when shown.length > 1:
          final a = pick(shown);
          final b = pick(shown.where((id) => id != a).toList());
          steps.add('link $a $b');
          final before = await state();
          final pair = await engine.linkSamePayment(a, b);
          expect(pair == null, split.containsAll([a, b]));
          if (pair != null) {
            await engine.unlinkSamePayment(pair.copyId);
            expect(await state(), before, reason: 'undo is exact');
            expect(await engine.linkSamePayment(a, b), pair);
            linked[pair.copyId] = pair.keptId;
          }
        case 4 when copies.isNotEmpty:
          final copy = pick(copies.keys.toList());
          steps.add('undo $copy');
          await engine.unlinkSamePayment(copy);
          linked.remove(copy);
        case 5 when copies.isNotEmpty:
          final kept = root(copies, pick(copies.keys.toList()));
          steps.add('undo all of $kept');
          await engine.unlinkAllCopies(kept);
          linked.removeWhere((copy, _) => isUnder(copy, kept));
        // Only a payment that holds a message is joined by another.
        case 6 || 7 when held.isNotEmpty:
          final onTyped = held.values.where(typed.containsKey).toList();
          final row = pick(onTyped.isEmpty ? held.values.toList() : onTyped);
          final TxnRow(bank: own, :accountLast4) = await engine.database
              .transactionById(row);
          final (channel, bank) = pick([
            (Channel.notification, 'Google Pay'),
            (Channel.sms, 'HDFC'),
            (Channel.email, 'HDFC'),
          ]);
          // As ingest: one that names an account fits that of a reading.
          final accounts = {
            for (final r in await rowsOf(
              'SELECT id, account_last4 AS a FROM transactions',
            ))
              if (isUnder(r['id']! as int, row)) ?r['a'] as String?,
          };
          final account = bank == 'HDFC' && random.nextBool()
              ? pick(accounts.isEmpty ? ['1234'] : accounts.toList())
              : null;
          final filled = await fillLinked(
            engine.database,
            row,
            {'bank': bank, 'accountLast4': account, 'counterparty': 'SHOP'},
            banks,
            sure: account != null,
          );
          expect(filled || !typed.containsKey(row), isTrue);
          if (!filled) {
            await (engine.database.update(
              engine.database.transactions,
            )..where((t) => t.id.equals(row))).write(
              TransactionsCompanion(
                bank: Value(own == 'Google Pay' ? bank : own),
                accountLast4: Value(accountLast4 ?? account),
              ),
            );
          }
          final event = await join(
            row,
            channel,
            bank: bank,
            accountLast4: account,
          );
          steps.add('${channel.name} $event joins $row');
          joined.add(event);
          if (channel == Channel.email) emails.add(event);
        case 8:
          steps.add('rescan');
          await engine.rescan(FakeArchive(inbox)).drain<void>();
        case 9:
          steps.add('delete emails');
          final rows = await rowIds();
          await engine.deleteEmailOnlyTransactions();
          final gone = rows.difference(await rowIds());
          expect(emailRows, containsAll(gone), reason: 'only emails go');
          // One stays when a payment it is linked to has another message: a
          // copy only for one that joined, and could be told of by it alone.
          final others = held.keys.where((e) => !emails.contains(e));
          for (final id in emailRows.intersection(rows)) {
            final top = root(linked, id);
            final keeps = others.where((e) => held[e] == top);
            if (keeps.every((e) => id != top && !joined.contains(e))) {
              expect(gone, contains(id), reason: 'email $id goes');
            }
          }
          // The copies of a payment that went are copies of the one above it.
          // With none above they stay one payment: one is kept and the others
          // are its copies, but for those with a split like its own.
          final orphaned = <int, List<int>>{};
          for (final id in [...linked.keys]) {
            if (gone.contains(id) || !gone.contains(linked[id])) continue;
            var above = linked[id]!;
            while (gone.contains(above) && linked[above] != null) {
              above = linked[above]!;
            }
            if (gone.contains(above)) {
              linked.remove(id);
              (orphaned[above] ??= []).add(id);
            } else {
              linked[id] = above;
            }
          }
          linked.removeWhere((copy, _) => gone.contains(copy));
          final now = await links();
          for (final under in orphaned.values) {
            final apart = [
              for (final id in under)
                if (now[id] == null) id,
            ];
            if (apart.length > 1) {
              expect(split, containsAll(apart), reason: 'still one payment');
            }
            for (final id in under) {
              if (now[id] case final kept?) {
                expect(under, contains(kept), reason: 'linked among them');
                linked[id] = kept;
              }
            }
          }
          // An email the kept payment holds since is no longer its own.
          made.removeWhere((event, _) => emails.contains(event));
          joined.removeAll(emails);
        case 10 when split.any(shown.contains):
          final id = pick(split.where(shown.contains).toList());
          steps.add('clear split of $id');
          await engine.clearSplitShare(id);
          split.remove(id);
      }
      await check();
    }

    steps.add('undo everything');
    for (var left = await links(); left.isNotEmpty; left = await links()) {
      await engine.unlinkAllCopies(root(left, left.keys.first));
    }
    linked.clear();
    await check();
    final held = await holders();
    for (final id in await rowIds()) {
      final (row, events) = added[id]!;
      final holds = {...held.keys.where((e) => held[e] == id)};
      // A message that joined since may have told it more.
      if (!holds.every(events.contains)) continue;
      expect(
        await engine.database.transactionById(id),
        row,
        reason: '$id is as it was added',
      );
    }
  }

  // A failure prints its seed and steps. To run more seeds:
  // `SEED=1000 SEEDS=5000 dart test test/same_payment_test.dart -n 'any order'`.
  for (final (name, run) in [
    ('payments, links and messages in any order lose nothing', play),
    ('a link never makes more payments count', compare),
  ]) {
    test(name, () async {
      int setting(String name, int normal) =>
          int.parse(Platform.environment[name] ?? '$normal');
      final first = setting('SEED', 1);
      final seeds = setting('SEEDS', 200);
      for (var seed = first; seed < first + seeds; seed++) {
        final steps = <String>[];
        await empty();
        try {
          await run(Random(seed), steps);
        } on Object catch (e, stack) {
          Error.throwWithStackTrace(
            'seed $seed: ${steps.join(', ')}\n$e',
            stack,
          );
        }
      }
    }, timeout: Timeout.none);
  }

  test('each invalid call throws', () async {
    final a = await add();
    final b = await add();
    final c = await add();
    final more = await add(rupees: 451);
    final credit = await add(direction: 'credit', ledgerClass: 'income');
    for (final (x, y) in [(a, a), (a, 999), (999, a), (a, more), (a, credit)]) {
      await expectLater(engine.linkSamePayment(x, y), throwsArgumentError);
    }
    await expectLater(engine.unlinkSamePayment(a), throwsArgumentError);
    await engine.linkSamePayment(a, b);
    await expectLater(engine.linkSamePayment(b, c), throwsArgumentError);
    await expectLater(engine.linkSamePayment(c, b), throwsArgumentError);
    // A copy is hidden: nothing is written to it.
    await expectLater(
      engine.setExcluded(b, excluded: true),
      throwsArgumentError,
    );
    await expectLater(
      engine.setSplitShare(b, splitId: 's', myShare: const Paise(1)),
      throwsArgumentError,
    );
    await expectLater(
      engine.editManualEntry(b, label: 'x'),
      throwsArgumentError,
    );
    expect(await engine.deleteManualEntry(b), DeleteEntryResult.notManual);
    expect((await entry(a)).copyIds, [b]);
  });

  test("a copy's id acts on the kept payment", () async {
    final a = await add();
    final b = await add();
    await engine.linkSamePayment(a, b);

    await engine.setNote(b, 'for tea');
    expect((await entry(a)).note, 'for tea');
    await engine.setCategory(b, 'food');
    expect((await entry(a)).category, 'food');
    expect((await engine.paymentById(b))!.entry.id, a);
    await engine.clearCategory(b);
    expect((await entry(a)).category, isNot('food'));
  });

  test('deleting a kept hand-added entry deletes its copy', () async {
    Future<int> manual() => engine.addManualExpense(
      amount: const Paise(45000),
      occurredAt: at(5),
      label: 'tea',
    );
    final a = await manual();
    final b = await manual();
    final c = await manual();
    await engine.linkSamePayment(b, c);
    await engine.linkSamePayment(a, b);

    expect(await engine.deleteManualEntry(a), DeleteEntryResult.deleted);

    expect(await rowsOf('SELECT id FROM transactions'), isEmpty);
    expect(await rowsOf('SELECT 1 FROM user_decisions'), isEmpty);
  });
}
