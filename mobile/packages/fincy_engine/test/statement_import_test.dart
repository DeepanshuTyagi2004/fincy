import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/counterparty.dart';
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;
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

Future<int> _insertLedger(
  FincyEngine engine, {
  required int rupees,
  required DateTime at,
  String direction = 'debit',
  String bank = 'Canara',
  String? last4,
  String? reference,
}) => engine.database
    .into(engine.database.transactions)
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
    // The day-5 row is closest to the first ledger row, but its UTR names the
    // second. If it took the first, the day-4 row would have nothing left in
    // reach.
    final p = await preview(
      _reading([
        _row(4, 700, Direction.debit, 100),
        _row(5, 700, Direction.debit, 100, reference: '222222222222'),
      ]),
    );
    expect((p.alreadyInFincy, p.toAdd), (2, 0));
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
    await _insertLedger(engine, rupees: 300, at: _at(6), bank: 'HDFC');
    await _insertLedger(engine, rupees: 300, at: _at(6), last4: '999');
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
}
