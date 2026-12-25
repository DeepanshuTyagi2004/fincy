import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/counterparty.dart';
import 'package:fincy_engine/src/store/database.dart'
    show SourceEventsCompanion, TransactionsCompanion, TxnEventsCompanion;
import 'package:test/test.dart';

import 'support.dart';

final _now = DateTime.utc(2026, 12, 13, 12);

DateTime _day(int d) => DateTime.utc(2026, 12, d);

DateTime _at(int day, [int hour = 10]) => DateTime.utc(2026, 12, day, hour);

String _two(int n) => n.toString().padLeft(2, '0');

IncomingSms _debit(int rupees, int balance, DateTime at) => smsOf(
  'An amount of INR $rupees.00 has been DEBITED to your '
  'account XXX111 on ${_two(at.day)}/12/2026. Total Avail.bal INR '
  '$balance.00. Dial 1930 to report cyber fraud- Canara Bank',
  at,
  sender: 'VM-CANBNK',
);

IncomingSms _credit(int rupees, int balance, DateTime at) => smsOf(
  'An amount of INR $rupees.00 has been CREDITED to your '
  'account XXX111 on ${_two(at.day)}/12/2026.Total Avail.bal INR '
  '$balance.00.- Canara Bank',
  at,
  sender: 'VM-CANBNK',
);

StatementRow _row(
  int day,
  int rupees,
  Direction direction,
  int balance, {
  String? payee,
  String? reference,
  int position = 0,
}) => StatementRow(
  day: _day(day),
  amount: Paise(rupees * 100),
  direction: direction,
  balance: Paise(balance * 100),
  payee: payee == null ? null : CounterpartyName.tryFrom(payee),
  reference: reference,
  positionInDay: position,
);

StatementReading _reading(List<StatementRow> rows, {String? last4 = '111'}) =>
    StatementReading(
      bankId: 'canara',
      accountLast4: last4,
      from: rows.first.day,
      to: rows.last.day,
      rows: rows,
      unreadable: 0,
    );

var _fingerprints = 0;

/// A ledger row. With [fromMessage] an SMS event stands behind it; without,
/// it is a typed-in row (no events).
Future<int> _insertLedger(
  FincyEngine engine, {
  required int rupees,
  required DateTime at,
  String direction = 'debit',
  String bank = 'Canara',
  String? last4,
  String? reference,
  bool fromMessage = false,
}) async {
  final db = engine.database;
  final id = await db
      .into(db.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: rupees * 100,
          direction: direction,
          ledgerClass: direction == 'debit' ? 'spend' : 'income',
          occurredAt: at,
          bank: bank,
          accountLast4: Value(last4),
          reference: Value(reference),
          method: 'upi',
        ),
      );
  if (fromMessage) {
    final event = await db
        .into(db.sourceEvents)
        .insert(
          SourceEventsCompanion.insert(
            sender: 'VM-TEST',
            fingerprint: 'fp${++_fingerprints}',
            receivedAt: at,
            outcome: 'parsed',
            channel: Value(Channel.sms.name),
          ),
        );
    await db
        .into(db.txnEvents)
        .insert(TxnEventsCompanion.insert(txnId: id, eventId: event));
  }
  return id;
}

void main() {
  late FincyEngine engine;

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  Future<StatementPreview> preview(StatementReading r) =>
      engine.previewStatement(r, bank: 'Canara', accountLast4: '111');

  Future<int> import(StatementReading r) =>
      engine.importStatement(r, bank: 'Canara', accountLast4: '111');

  Future<int> ledgerCount() async =>
      (await engine.database.select(engine.database.transactions).get()).length;

  /// The time of the ledger row [row] matches, or null when that is on another
  /// day: a credit listed right after a match is added one second after it, and
  /// at noon IST when the match is on another day.
  Future<DateTime?> matchedOnDay(StatementRow row) async {
    final credit = _row(row.day.day, 1, Direction.credit, 1, position: 1);
    expect(await import(_reading([row, credit])), 1);
    final added = await (engine.database.select(
      engine.database.transactions,
    )..where((t) => t.direction.equals('credit'))).getSingle();
    final at = added.occurredAt.toUtc();
    return at == DateTime.utc(2026, 12, row.day.day, 6, 30)
        ? null
        : at.subtract(const Duration(seconds: 1));
  }

  test('readStatementPages reads with the engine bundle', () {
    final r = engine.readStatementPages([
      File('test/fixtures/statements/canara.txt').readAsStringSync(),
    ]);
    expect(r.bankId, 'canara');
    expect(r.rows, isNotEmpty);
    final bank = engine.supportedBanks.firstWhere((b) => b.id == r.bankId);
    expect((bank.name, engine.bankRowName(bank)), ('Canara Bank', 'Canara'));
  });

  test('matches rows already in Fincy', () async {
    await engine.ingest([_debit(500, 9500, _at(6))]);
    for (final day in [5, 6, 7]) {
      final p = await preview(
        _reading([_row(day, 500, Direction.debit, 9500)]),
      );
      expect(p.alreadyInFincy, 1, reason: 'day $day');
      expect(p.toAdd, 0);
    }
    final far = await preview(_reading([_row(9, 500, Direction.debit, 9500)]));
    expect((far.alreadyInFincy, far.toAdd), (0, 1));
    expect(await import(_reading([_row(6, 500, Direction.debit, 9500)])), 0);
    expect(await ledgerCount(), 1);
  });

  test('UTR match wins over a closer date', () async {
    await _insertLedger(
      engine,
      rupees: 700,
      at: _at(5),
      last4: '111',
      reference: '111111111111',
    );
    await _insertLedger(
      engine,
      rupees: 700,
      at: _at(6),
      last4: '111',
      reference: '222222222222',
    );
    // Day 5 is closest to the first ledger row, but the UTR names the second.
    expect(
      await matchedOnDay(
        _row(5, 700, Direction.debit, 100, reference: '222222222222'),
      ),
      isNull,
    );
  });

  test('matching is one-to-one', () async {
    await engine.ingest([_debit(500, 9500, _at(6))]);
    final reading = _reading([
      _row(6, 500, Direction.debit, 9500),
      _row(6, 500, Direction.debit, 9000, position: 1),
    ]);
    final p = await preview(reading);
    expect((p.alreadyInFincy, p.toAdd), (1, 1));
    expect(await import(reading), 1);
    expect(await ledgerCount(), 2);
  });

  test('adds the missing rows as statement payments', () async {
    final reading = _reading([
      _row(8, 1250, Direction.debit, 20000, payee: 'Chai Point'),
      _row(9, 3000, Direction.credit, 50000, payee: 'Ravi', position: 0),
    ]);
    expect((await preview(reading)).toAdd, 2);
    expect(await import(reading), 2);
    final rows = await engine.database
        .select(engine.database.transactions)
        .get();
    final debit = rows.singleWhere((t) => t.direction == 'debit');
    expect(debit.amountPaise, 125000);
    expect(debit.counterparty, 'Chai Point');
    expect(debit.bank, 'Canara');
    expect(debit.accountLast4, '111');
    expect(debit.ledgerClass, 'spend');
    expect(debit.occurredAt.toUtc(), DateTime.utc(2026, 12, 8, 6, 30));
    final events = await engine.database
        .select(engine.database.sourceEvents)
        .get();
    expect(events.map((e) => e.channel).toSet(), {'statement'});
    expect(events.every((e) => e.outcome == 'parsed'), isTrue);
    expect(events.map((e) => e.balancePaise).toSet(), {2000000, 5000000});
    expect(
      (await engine.database.select(engine.database.txnEvents).get()),
      hasLength(2),
    );
    final month = await engine.monthSummary(2026, 12);
    expect(month.spend, const Paise(125000));
    expect(month.income, const Paise(300000));
  });

  test('a row left out is not stored and is offered again', () async {
    final rows = [
      _row(1, 100, Direction.debit, 900, payee: 'CHAI POINT'),
      _row(2, 200, Direction.debit, 700, payee: 'BOOK STALL'),
    ];
    final reading = _reading(rows);
    final first = await preview(reading);
    expect(first.missing, rows);
    expect(
      await engine.importStatement(
        reading,
        bank: 'Canara',
        accountLast4: '111',
        leaveOut: {first.missing.first},
      ),
      1,
    );
    final again = await preview(reading);
    expect(again.alreadyInFincy, 1);
    expect(again.missing, [rows.first]);
    expect(await import(reading), 1);
    expect(await ledgerCount(), 2);
  });

  test('leaving out a matched row changes nothing for it', () async {
    await _insertLedger(engine, rupees: 100, at: DateTime.utc(2026, 12, 1, 6));
    final rows = [_row(1, 100, Direction.debit, 900)];
    expect(
      await engine.importStatement(
        _reading(rows),
        bank: 'Canara',
        accountLast4: '111',
        leaveOut: rows.toSet(),
      ),
      0,
    );
    expect((await preview(_reading(rows))).alreadyInFincy, 1);
  });

  test('re-import adds nothing', () async {
    final reading = _reading([
      _row(8, 1250, Direction.debit, 20000),
      _row(8, 1250, Direction.debit, 18750, position: 1),
    ]);
    expect(await import(reading), 2);
    expect((await preview(reading)).toAdd, 0);
    expect(await import(reading), 0);
    expect(await ledgerCount(), 2);
  });

  test('added rows carry their balance and close a gap', () async {
    // Gaps count from the first read: start it before the messages arrive.
    await engine.balanceGaps(now: DateTime.utc(2026, 12, 1));
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9500, _at(6)),
      _credit(200, 10180, _at(7)),
    ]);
    expect(await engine.balanceGaps(now: _now), hasLength(1));
    // The missed 480 credit came after the day-6 debit the statement matches.
    final reading = _reading([
      _row(6, 500, Direction.debit, 9500),
      _row(6, 480, Direction.credit, 9980, payee: 'Ravi', position: 1),
    ]);
    expect(await import(reading), 1);
    expect(await engine.balanceGaps(now: _now), isEmpty);
    final added = await engine.database
        .select(engine.database.sourceEvents)
        .get();
    final event = added.singleWhere((e) => e.channel == 'statement');
    expect(event.balancePaise, 998000);
    final debit = await (engine.database.select(
      engine.database.transactions,
    )..where((t) => t.direction.equals('debit'))).getSingle();
    final credit = await (engine.database.select(
      engine.database.transactions,
    )..where((t) => t.counterparty.equals('Ravi'))).getSingle();
    expect(
      credit.occurredAt.toUtc(),
      debit.occurredAt.toUtc().add(const Duration(seconds: 1)),
    );
    expect(event.receivedAt.toUtc(), credit.occurredAt.toUtc());
  });

  test('a row before a matched one sits one second earlier', () async {
    await engine.ingest([_debit(500, 9500, _at(6))]);
    final reading = _reading([
      _row(6, 480, Direction.credit, 9020, payee: 'Ravi'),
      _row(6, 500, Direction.debit, 9500, position: 1),
    ]);
    expect(await import(reading), 1);
    final debit = await (engine.database.select(
      engine.database.transactions,
    )..where((t) => t.direction.equals('debit'))).getSingle();
    final credit = await (engine.database.select(
      engine.database.transactions,
    )..where((t) => t.direction.equals('credit'))).getSingle();
    expect(
      credit.occurredAt.toUtc(),
      debit.occurredAt.toUtc().subtract(const Duration(seconds: 1)),
    );
  });

  test('an anchor from another IST day does not move an added row', () async {
    // 23:50 IST on day 5 is 18:20 UTC.
    await _insertLedger(
      engine,
      rupees: 500,
      at: DateTime.utc(2026, 12, 5, 18, 20),
      last4: '111',
    );
    final reading = _reading([
      _row(6, 500, Direction.debit, 9500),
      _row(6, 480, Direction.credit, 9980, payee: 'Ravi', position: 1),
    ]);
    expect(await import(reading), 1);
    final credit = await (engine.database.select(
      engine.database.transactions,
    )..where((t) => t.direction.equals('credit'))).getSingle();
    // 12:00 IST on day 6.
    expect(credit.occurredAt.toUtc(), DateTime.utc(2026, 12, 6, 6, 30));
  });

  test('a ledger row without account on the same bank matches', () async {
    await _insertLedger(engine, rupees: 300, at: _at(6));
    final p = await preview(_reading([_row(6, 300, Direction.debit, 100)]));
    expect((p.alreadyInFincy, p.toAdd), (1, 0));
  });

  test('another bank or another account does not match', () async {
    await _insertLedger(
      engine,
      rupees: 300,
      at: _at(6),
      bank: 'HDFC',
      fromMessage: true,
    );
    await _insertLedger(
      engine,
      rupees: 300,
      at: _at(6),
      last4: '999',
      fromMessage: true,
    );
    final p = await preview(_reading([_row(6, 300, Direction.debit, 100)]));
    expect((p.alreadyInFincy, p.toAdd), (0, 1));
  });

  test('unreadable rows are passed through to the preview', () async {
    final reading = StatementReading(
      bankId: 'canara',
      accountLast4: '111',
      from: _day(6),
      to: _day(6),
      rows: [_row(6, 300, Direction.debit, 100)],
      unreadable: 2,
    );
    expect((await preview(reading)).unreadable, 2);
  });

  group('a payment the ledger holds under another name', () {
    test('a hand-added row matches, whatever bank it was given', () async {
      await engine.addManualIncome(
        amount: const Paise(48000),
        occurredAt: _at(6),
        label: 'Ravi',
      );
      final p = await preview(
        _reading([_row(6, 480, Direction.credit, 9980, payee: 'Ravi')]),
      );
      expect((p.alreadyInFincy, p.toAdd), (1, 0));
      expect(
        await import(
          _reading([_row(6, 480, Direction.credit, 9980, payee: 'Ravi')]),
        ),
        0,
      );
      expect(await ledgerCount(), 1);
    });

    test('a typed-in row on a real bank and account matches', () async {
      await engine.addManualIncome(
        amount: const Paise(48000),
        occurredAt: _at(6),
        label: 'Ravi',
        bank: 'slice',
        accountLast4: '111',
      );
      final p = await preview(_reading([_row(6, 480, Direction.credit, 1)]));
      expect((p.alreadyInFincy, p.toAdd), (1, 0));
    });

    test('a typed-in row of another account does not match', () async {
      await engine.addManualIncome(
        amount: const Paise(48000),
        occurredAt: _at(6),
        label: 'Ravi',
        bank: 'Canara',
        accountLast4: '999',
      );
      final p = await preview(_reading([_row(6, 480, Direction.credit, 1)]));
      expect((p.alreadyInFincy, p.toAdd), (0, 1));
    });

    test('a payment-app notification row matches', () async {
      await engine.ingestNotifications([
        notificationOf(
          title: 'Ravi Kumar paid you ₹250',
          text: 'Tap to see details',
          at: _at(6),
        ),
      ]);
      final p = await preview(
        _reading([_row(6, 250, Direction.credit, 9980, payee: 'Ravi Kumar')]),
      );
      expect((p.alreadyInFincy, p.toAdd), (1, 0));
    });

    test('an email row with no known bank matches', () async {
      await _insertLedger(
        engine,
        rupees: 300,
        at: _at(6),
        bank: 'Email',
        fromMessage: true,
      );
      final p = await preview(_reading([_row(6, 300, Direction.debit, 100)]));
      expect((p.alreadyInFincy, p.toAdd), (1, 0));
    });

    test('a masked ending of 3 digits matches the 4-digit one', () async {
      await engine.ingest([_debit(500, 9500, _at(6))]);
      final reading = _reading([_row(6, 500, Direction.debit, 9500)]);
      final p = await engine.previewStatement(
        reading,
        bank: 'Canara',
        accountLast4: '2111',
      );
      expect((p.alreadyInFincy, p.toAdd), (1, 0));
      final other = await engine.previewStatement(
        reading,
        bank: 'Canara',
        accountLast4: '2999',
      );
      expect((other.alreadyInFincy, other.toAdd), (0, 1));
    });

    test('SBI rows named "State Bank of India" and "SBI" match', () async {
      await _insertLedger(
        engine,
        rupees: 300,
        at: _at(6),
        bank: 'State Bank of India',
        last4: '5678',
        fromMessage: true,
      );
      final reading = _reading([
        _row(6, 300, Direction.debit, 100),
      ], last4: '5678');
      final p = await engine.previewStatement(
        reading,
        bank: 'SBI',
        accountLast4: '5678',
      );
      expect((p.alreadyInFincy, p.toAdd), (1, 0));
    });

    test('a real bank row never matches a statement of another bank', () async {
      await _insertLedger(
        engine,
        rupees: 300,
        at: _at(6),
        bank: 'HDFC',
        fromMessage: true,
      );
      final p = await preview(_reading([_row(6, 300, Direction.debit, 100)]));
      expect((p.alreadyInFincy, p.toAdd), (0, 1));
    });

    test('a real row is taken before a typed-in one', () async {
      await _insertLedger(engine, rupees: 300, at: _at(6));
      await _insertLedger(
        engine,
        rupees: 300,
        at: _at(5),
        last4: '111',
        fromMessage: true,
      );
      // The real day-5 row goes first, although the typed-in one is nearer.
      expect(await matchedOnDay(_row(6, 300, Direction.debit, 100)), isNull);
    });
  });

  group('a debit card payment carries the card ending, not the account', () {
    IncomingSms cardSms(String kind, {String card = '9876', int day = 6}) =>
        smsOf(
          'Thank you for using Canara Bank $kind Card XX$card for Rs 500.00 '
          'at DMART on ${_two(day)}-12-26',
          _at(day),
          sender: 'VM-CANBNK',
        );

    final oneRow = _reading([_row(6, 500, Direction.debit, 9500)]);
    final twoRows = _reading([
      _row(6, 500, Direction.debit, 9500),
      _row(6, 500, Direction.debit, 9000, position: 1),
    ]);

    Future<(int, int)> counts(StatementReading r) async {
      final p = await preview(r);
      return (p.alreadyInFincy, p.toAdd);
    }

    test('the same or an adjacent day matches, further does not', () async {
      await engine.ingest([cardSms('Debit')]);
      for (final day in [5, 6, 7]) {
        expect(
          await counts(_reading([_row(day, 500, Direction.debit, 9500)])),
          (1, 0),
          reason: 'day $day',
        );
      }
      expect(await counts(_reading([_row(8, 500, Direction.debit, 1)])), (
        0,
        1,
      ));
      expect(await import(oneRow), 0);
      expect(await ledgerCount(), 1);
    });

    test('a bank template for a debit card matches', () async {
      await engine.ingest([
        smsOf(
          'Spent Rs.500 From HDFC Bank Card x9876 At DMART '
          '2026-12-06:10:00:00',
          _at(6),
        ),
      ]);
      final p = await engine.previewStatement(
        oneRow,
        bank: 'HDFC',
        accountLast4: '111',
      );
      expect((p.alreadyInFincy, p.toAdd), (1, 0));
    });

    test('a credit card payment never matches', () async {
      await engine.ingest([cardSms('Credit')]);
      expect(await counts(oneRow), (0, 1));
    });

    test('a credit card payment with no ending never matches', () async {
      await engine.ingest([
        smsOf(
          'Your slice credit card transaction of Rs 500.00 on DMART is '
          'successful',
          _at(6),
          sender: 'VM-SLCBNK',
        ),
      ]);
      expect((await engine.watchLedger().first).single.method.name, 'card');
      final p = await engine.previewStatement(
        oneRow,
        bank: 'slice',
        accountLast4: '111',
      );
      expect((p.alreadyInFincy, p.toAdd), (0, 1));
    });

    test('another bank does not match', () async {
      await engine.ingest([cardSms('Debit')]);
      final p = await engine.previewStatement(
        oneRow,
        bank: 'HDFC',
        accountLast4: '111',
      );
      expect((p.alreadyInFincy, p.toAdd), (0, 1));
    });

    test('a credit row does not match', () async {
      await engine.ingest([cardSms('Debit')]);
      expect(await counts(_reading([_row(6, 500, Direction.credit, 1)])), (
        0,
        1,
      ));
    });

    test('one payment satisfies one row, two satisfy two', () async {
      await engine.ingest([cardSms('Debit')]);
      expect(await counts(twoRows), (1, 1));
      await engine.ingest([cardSms('Debit', day: 7)]);
      expect(await counts(twoRows), (2, 0));
    });

    test('an account match goes first', () async {
      await engine.ingest([cardSms('Debit')]);
      await _insertLedger(
        engine,
        rupees: 500,
        at: _at(5),
        last4: '111',
        fromMessage: true,
      );
      // The day-5 account row is taken although the card row is nearer.
      expect(await matchedOnDay(_row(6, 500, Direction.debit, 100)), isNull);
    });

    test('two cards that fit are ambiguous: the row is added', () async {
      await engine.ingest([cardSms('Debit'), cardSms('Debit', card: '5555')]);
      expect(await counts(oneRow), (0, 1));
    });
  });

  group('the nearest ledger row is taken', () {
    test('the closest day wins over the lower id', () async {
      await _insertLedger(engine, rupees: 700, at: _at(5), last4: '111');
      await _insertLedger(engine, rupees: 700, at: _at(6), last4: '111');
      expect(await matchedOnDay(_row(6, 700, Direction.debit, 100)), _at(6));
    });

    test('a tie on the day goes to the lower id', () async {
      await _insertLedger(engine, rupees: 700, at: _at(6, 14), last4: '111');
      await _insertLedger(engine, rupees: 700, at: _at(6, 9), last4: '111');
      expect(
        await matchedOnDay(_row(6, 700, Direction.debit, 100)),
        _at(6, 14),
      );
    });
  });

  group('a row gives up its ledger row when another row needs it', () {
    test('it moves to its other candidate, and nothing is added', () async {
      await _insertLedger(engine, rupees: 700, at: _at(11), last4: '111');
      await _insertLedger(engine, rupees: 700, at: _at(9), last4: '111');
      // Day 10 fits both and takes day 11 (lower id), all that day 12 fits.
      final reading = _reading([
        _row(10, 700, Direction.debit, 100),
        _row(12, 700, Direction.debit, 100),
      ]);
      final p = await preview(reading);
      expect((p.alreadyInFincy, p.toAdd), (2, 0));
      expect(await import(reading), 0);
      expect(await ledgerCount(), 2);
    });

    test('a chain of rows moves', () async {
      await _insertLedger(engine, rupees: 700, at: _at(7), last4: '111');
      await _insertLedger(engine, rupees: 700, at: _at(9), last4: '111');
      await _insertLedger(engine, rupees: 700, at: _at(5), last4: '111');
      // Day 6 takes day 7 and day 8 takes day 9, all that day 10 fits: day 8
      // moves to day 7, and day 6 to day 5.
      final p = await preview(
        _reading([
          _row(6, 700, Direction.debit, 100),
          _row(8, 700, Direction.debit, 100),
          _row(10, 700, Direction.debit, 100),
        ]),
      );
      expect((p.alreadyInFincy, p.toAdd), (3, 0));
    });

    test('it moves to its next best candidate', () async {
      await _insertLedger(engine, rupees: 700, at: _at(5), last4: '111');
      await _insertLedger(
        engine,
        rupees: 700,
        at: _at(5),
        last4: '111',
        fromMessage: true,
      );
      await _insertLedger(
        engine,
        rupees: 700,
        at: _at(7, 11),
        last4: '111',
        fromMessage: true,
      );
      await _insertLedger(engine, rupees: 700, at: _at(6), last4: '111');
      // Day 6 takes the first message's row, on day 5, and gives it up as
      // day 4 needs it. The other message's row, on day 7, goes before the typed-in one
      // on day 6, so the credit has no match on its day to follow.
      final reading = _reading([
        _row(6, 700, Direction.debit, 100),
        _row(6, 1, Direction.credit, 1, position: 1),
        _row(4, 700, Direction.debit, 100),
        _row(4, 700, Direction.debit, 100, position: 1),
      ]);
      expect(await import(reading), 1);
      final credit = await (engine.database.select(
        engine.database.transactions,
      )..where((t) => t.direction.equals('credit'))).getSingle();
      expect(credit.occurredAt.toUtc(), DateTime.utc(2026, 12, 6, 6, 30));
    });

    test('a row with no payment left is added once', () async {
      await _insertLedger(engine, rupees: 700, at: _at(11), last4: '111');
      await _insertLedger(engine, rupees: 700, at: _at(9), last4: '111');
      final reading = _reading([
        _row(10, 700, Direction.debit, 300),
        _row(12, 700, Direction.debit, 200),
        _row(12, 700, Direction.debit, 100, position: 1),
      ]);
      expect(await import(reading), 1);
      expect(await import(reading), 0);
      expect(await ledgerCount(), 3);
    });

    test('a row matched by its UTR never moves', () async {
      await _insertLedger(
        engine,
        rupees: 700,
        at: _at(11),
        last4: '111',
        reference: '222222222222',
      );
      await _insertLedger(engine, rupees: 700, at: _at(9), last4: '111');
      final p = await preview(
        _reading([
          _row(10, 700, Direction.debit, 100, reference: '222222222222'),
          _row(12, 700, Direction.debit, 100),
        ]),
      );
      expect((p.alreadyInFincy, p.toAdd), (1, 1));
    });

    group("with an alert of another bank's app, which names no account", () {
      Future<void> alert(int day, {String text = '', String ref = ''}) =>
          engine.ingestNotifications([
            notificationOf(
              package: 'com.hdfcbank.android.now',
              text:
                  '$text₹700.00 debited from your account to Sharma Tea '
                  'Stall$ref',
              at: _at(day),
            ),
          ]);
      Future<int> bankRow(int day) => _insertLedger(
        engine,
        rupees: 700,
        at: _at(day),
        last4: '111',
        fromMessage: true,
      );
      StatementReading lines(String payee, {String? reference}) => _reading([
        _row(10, 700, Direction.debit, 200, payee: payee, reference: reference),
        _row(12, 700, Direction.debit, 100, payee: 'SHARMA TEA'),
      ]);

      /// The day of the alert's row, the bank and account it is on, whether it
      /// counts, and the balance of the line stored on it.
      Future<(int, String, String?, bool, int?)> alertRow() async {
        final db = engine.database;
        final row = await (db.select(
          db.transactions,
        )..where((t) => t.counterparty.equals('Sharma Tea Stall'))).getSingle();
        final line = await (db.select(
          db.sourceEvents,
        )..where((e) => e.channel.equals('statement'))).getSingleOrNull();
        final counted = (await engine.watchLedger().first)
            .where((e) => e.ledgerClass != LedgerClass.needsReview)
            .any((e) => e.id == row.id);
        return (
          row.occurredAt.toUtc().day,
          row.bank,
          row.accountLast4,
          counted,
          line?.balancePaise,
        );
      }

      test(
        'a line that moves onto it is stored on it, and it counts',
        () async {
          await bankRow(11);
          await alert(9, text: 'Hooray! ');
          expect(await alertRow(), (9, 'HDFC', null, false, null));
          final reading = lines('SHARMA TEA');
          expect(await import(reading), 0);
          expect(await alertRow(), (9, 'Canara', '111', true, 20000));
          expect(await import(reading), 0);
          expect(await ledgerCount(), 2);
        },
      );

      test(
        'the line that gets it is stored on it, not the one that left',
        () async {
          await alert(11);
          await bankRow(9);
          final reading = lines('SHARMA TEA');
          expect(await import(reading), 0);
          expect(await alertRow(), (11, 'Canara', '111', true, 10000));
          expect(await import(reading), 0);
          expect(await ledgerCount(), 2);
        },
      );

      test('a line to another payee does not move onto it', () async {
        await bankRow(11);
        await alert(9);
        expect(await import(lines('GUPTA MEDICALS')), 1);
        expect((await alertRow()).$2, 'HDFC');
      });

      // One of the same kind, and one only this bank writes.
      for (final other in ['634512345679', 'TXN99817']) {
        test('a line with reference $other does not move onto it', () async {
          await bankRow(11);
          await alert(9, ref: '. UPI Ref 634512345678');
          expect(await import(lines('SHARMA TEA', reference: other)), 1);
          expect((await alertRow()).$2, 'HDFC');
        });
      }
    });

    group('by debit card', () {
      Future<(int, int)> counts(List<int> days) async {
        final p = await preview(
          _reading([for (final d in days) _row(d, 500, Direction.debit, 100)]),
        );
        return (p.alreadyInFincy, p.toAdd);
      }

      Future<void> pay(String card, int day) => engine.ingest([
        smsOf(
          'Thank you for using Canara Bank Debit Card XX$card for Rs 500.00 '
          'at DMART on ${_two(day)}-12-26',
          _at(day),
          sender: 'VM-CANBNK',
        ),
      ]);

      test('a row moves between payments of one card', () async {
        await pay('9876', 7);
        await pay('9876', 5);
        expect(await counts([6, 8]), (2, 0));
      });

      test(
        'a row that two cards fit neither moves nor makes one move',
        () async {
          await pay('9876', 6);
          await pay('9876', 4);
          await pay('5555', 7);
          // Days 5 and 6 take days 6 and 7, all that day 8 fits.
          expect(await counts([5, 6, 8]), (2, 1));
          // Days 5 and 8 take days 6 and 7, and day 6 fits both cards.
          expect(await counts([5, 8, 6]), (2, 1));
        },
      );
    });
  });

  group('a message that comes after the import', () {
    Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

    // A statement credit of 480 on day 13, at the noon the import gave it.
    Future<void> importCredit({
      String bank = 'Canara',
      String? last4 = '111',
      int amount = 480,
      int day = 13,
    }) async {
      final reading = _reading([
        _row(day, amount, Direction.credit, 9980, payee: 'Ravi'),
      ], last4: last4);
      expect(
        await engine.importStatement(reading, bank: bank, accountLast4: last4),
        1,
      );
    }

    final noon = DateTime.utc(2026, 12, 13, 6, 30);

    test('the bank SMS for it joins the row and sets the real time', () async {
      await importCredit();
      final sms = _credit(480, 9980, DateTime.utc(2026, 12, 13, 9, 15));
      await engine.ingest([sms]);
      final entry = (await ledger()).single;
      expect(entry.channels, {Channel.statement, Channel.sms});
      expect(entry.occurredAt, DateTime.utc(2026, 12, 13, 9, 15));
      expect(entry.amount, const Paise(48000));
      expect(await ledgerCount(), 1);
    });

    test('an SMS rescan after the import adds nothing', () async {
      await importCredit();
      final sms = _credit(480, 9980, DateTime.utc(2026, 12, 13, 9, 15));
      await engine.ingest([sms]);
      await engine.ingest([sms]);
      expect(await ledgerCount(), 1);
    });

    test('an SMS of the next IST day joins, two days later does not', () async {
      await importCredit();
      await engine.ingest([_credit(480, 9980, DateTime.utc(2026, 12, 14, 9))]);
      expect(await ledgerCount(), 1);
      await engine.ingest([_credit(480, 9980, DateTime.utc(2026, 12, 15, 9))]);
      // The second SMS has an SMS on the row already: its own payment.
      expect(await ledgerCount(), 2);
    });

    test('an SMS two days away is another payment', () async {
      await importCredit();
      await engine.ingest([_credit(480, 9980, DateTime.utc(2026, 12, 15, 9))]);
      expect(await ledgerCount(), 2);
    });

    test('another amount or direction is another payment', () async {
      await importCredit();
      await engine.ingest([
        _credit(481, 9980, DateTime.utc(2026, 12, 13, 9)),
        _debit(480, 9500, DateTime.utc(2026, 12, 13, 9, 5)),
      ]);
      expect(await ledgerCount(), 3);
    });

    test('another account is another payment', () async {
      await importCredit();
      await engine.ingest([
        smsOf(
          'An amount of INR 480.00 has been CREDITED to your account XXX999 '
          'on 13/12/2026.Total Avail.bal INR 9980.00.- Canara Bank',
          DateTime.utc(2026, 12, 13, 9),
          sender: 'VM-CANBNK',
        ),
      ]);
      expect(await ledgerCount(), 2);
    });

    test('a different person on the message is another payment', () async {
      await engine.importStatement(
        _reading([_row(13, 480, Direction.credit, 9980, payee: 'Ravi Kumar')]),
        bank: 'Canara',
        accountLast4: '111',
      );
      await engine.ingest([
        smsOf(
          'An amount of INR 480.00 has been credited to XXXXXXX111 on '
          '13/12/2026 towards NEFT by Sender SURESH GUPTA, IFSC '
          'TEST0100000, Sender A/c XXXX8144, TEST BANK, Mumbai, UTR '
          'TESTN00000000001, Total Avail. Bal INR 9,980.00- Canara Bank',
          DateTime.utc(2026, 12, 13, 9),
          sender: 'VM-CANBNK',
        ),
      ]);
      expect(await ledgerCount(), 2);
    });

    test('a Gmail backfill after the import joins the row', () async {
      await importCredit(bank: 'HDFC', last4: '1234');
      final report = await engine.ingestEmails([
        emailOf(
          body:
              'Dear Customer, Amount of INR 480.00 has been credited to A/c '
              'XX1234 at MUMBAI on account of NEFT on 13-DEC-2026.',
          at: DateTime.utc(2026, 12, 13, 9, 15),
        ),
      ]);
      expect(report.parsed, 1);
      final entry = (await ledger()).single;
      expect(entry.channels, {Channel.statement, Channel.email});
      expect(entry.occurredAt, isNot(noon));
      expect(entry.occurredAt, DateTime.utc(2026, 12, 13, 9, 15));
    });

    test('a card payment with no UTR joins the statement row', () async {
      final reading = _reading([
        _row(8, 499, Direction.debit, 9000, payee: 'Swiggy'),
      ], last4: '1234');
      await engine.importStatement(reading, bank: 'HDFC', accountLast4: '1234');
      await engine.ingest([
        smsOf(
          'Rs.499 spent on HDFC Bank Card x1234 at SWIGGY on '
          '2026-12-08:15:30:00.',
          DateTime.utc(2026, 12, 8, 10),
        ),
      ]);
      final entry = (await ledger()).single;
      expect(entry.channels, {Channel.statement, Channel.sms});
      expect(entry.occurredAt, DateTime.utc(2026, 12, 8, 10));
    });

    test('a payment-app notification joins a statement row', () async {
      await importCredit();
      await engine.ingestNotifications([
        notificationOf(
          title: 'Ravi paid you ₹480',
          text: 'Tap to see details',
          at: DateTime.utc(2026, 12, 13, 9),
        ),
      ]);
      final entry = (await ledger()).single;
      expect(entry.channels, {Channel.statement, Channel.notification});
      expect(entry.occurredAt, DateTime.utc(2026, 12, 13, 9));
    });

    test(
      'a different UTR is another payment, the same or none joins',
      () async {
        String neft(String utr) =>
            'An amount of INR 480.00 has been credited to XXXXXXX111 on '
            '11/12/2026 towards NEFT by Sender ACME CORP, IFSC TEST0100000, '
            'Sender A/c XXXX8144, TEST BANK, Mumbai, UTR $utr, Total Avail. '
            'Bal INR 9,980.00- Canara Bank';
        await engine.importStatement(
          _reading([
            _row(
              10,
              480,
              Direction.credit,
              9980,
              payee: 'ACME CORP',
              reference: 'TESTN00000000002',
            ),
          ]),
          bank: 'Canara',
          accountLast4: '111',
        );
        await engine.ingest([
          smsOf(
            neft('TESTN00000000001'),
            DateTime.utc(2026, 12, 11, 9),
            sender: 'VM-CANBNK',
          ),
        ]);
        final rows = await ledger();
        expect(rows, hasLength(2));
        final statement = rows.singleWhere(
          (e) => e.channels.contains(Channel.statement),
        );
        expect(statement.occurredAt, DateTime.utc(2026, 12, 10, 6, 30));
      },
    );

    test('two statement rows that fit leave the message unsure', () async {
      final reading = _reading([
        _row(13, 480, Direction.credit, 9980, payee: 'Ravi'),
        _row(13, 480, Direction.credit, 10460, payee: 'Ravi', position: 1),
      ]);
      await import(reading);
      await engine.ingest([_credit(480, 9980, DateTime.utc(2026, 12, 13, 9))]);
      expect(await ledgerCount(), 3);
    });

    group('by debit card: the card ending is not the account', () {
      IncomingSms card({
        String kind = 'Debit',
        String ending = '9876',
        int hour = 10,
      }) => smsOf(
        'Thank you for using Canara Bank $kind Card XX$ending for Rs 500.00 '
        'at DMART on 06-12-26',
        _at(6, hour),
        sender: 'VM-CANBNK',
      );

      final oneRow = _reading([_row(6, 500, Direction.debit, 9500)]);

      test('the SMS joins the statement row, and keeps its ending', () async {
        await import(oneRow);
        await engine.ingest([card()]);
        final entry = (await ledger()).single;
        expect(entry.channels, {Channel.statement, Channel.sms});
        expect(entry.occurredAt, _at(6));
        expect(entry.accountLast4, '9876');
        // Its email then finds the same row, as when the SMS came first.
        await engine.ingestEmails([
          emailOf(
            from: 'alerts@canarabank.com',
            body:
                'Thank you for using Canara Bank Debit Card XX9876 for Rs '
                '500.00 at DMART on 06-12-26',
            at: _at(6, 11),
          ),
        ]);
        expect((await ledger()).single.channels, {
          Channel.statement,
          Channel.sms,
          Channel.email,
        });
        // A later statement of the same days still finds it.
        expect(await import(oneRow), 0);
      });

      test('an email first, then the SMS, is still one payment', () async {
        await import(oneRow);
        await engine.ingestEmails([
          emailOf(
            from: 'alerts@canarabank.com',
            body:
                'Thank you for using Canara Bank Debit Card XX9876 for Rs '
                '500.00 at DMART on 06-12-26',
            at: _at(6),
          ),
        ]);
        await engine.ingest([card(hour: 11)]);
        expect((await ledger()).single.channels, {
          Channel.statement,
          Channel.email,
          Channel.sms,
        });
      });

      test('two payments of one amount both count', () async {
        await import(oneRow);
        await engine.ingest([card()]);
        await engine.ingest([card(hour: 14)]);
        expect(await ledgerCount(), 2);
      });

      test('two statement rows that fit leave the message unsure', () async {
        await import(
          _reading([
            _row(6, 500, Direction.debit, 9500),
            _row(6, 500, Direction.debit, 9000, position: 1),
          ]),
        );
        await engine.ingest([card()]);
        final unsure = (await ledger()).singleWhere(
          (e) => e.channels.contains(Channel.sms),
        );
        expect(unsure.ledgerClass, LedgerClass.needsReview);
      });

      test('a row on the card ending is taken first', () async {
        await import(oneRow);
        await engine.importStatement(
          _reading([_row(6, 500, Direction.debit, 100)], last4: '9876'),
          bank: 'Canara',
          accountLast4: '9876',
        );
        await engine.ingest([card()]);
        final joined = (await ledger()).singleWhere(
          (e) => e.channels.contains(Channel.sms),
        );
        expect(joined.channels, {Channel.statement, Channel.sms});
        expect(await ledgerCount(), 2);
      });

      test('a credit card payment does not join', () async {
        await import(oneRow);
        await engine.ingest([card(kind: 'Credit')]);
        expect(await ledgerCount(), 2);
      });

      test('a debit card of another bank does not join', () async {
        await engine.importStatement(oneRow, bank: 'HDFC', accountLast4: '111');
        await engine.ingest([card()]);
        expect(await ledgerCount(), 2);
      });
    });
  });
}
