import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/reconcile/balance_gaps.dart';
import 'package:test/test.dart';

import 'support.dart';

final _now = DateTime.utc(2026, 12, 13, 12);

DateTime _at(int day, [int hour = 10]) => DateTime.utc(2026, 12, day, hour);

String _two(int n) => n.toString().padLeft(2, '0');

String _rupees(int n) => n.toString();

IncomingSms _debit(
  int rupees,
  int balance,
  DateTime at, {
  String acct = '111',
}) => smsOf(
  'An amount of INR ${_rupees(rupees)}.00 has been DEBITED to your '
  'account XXX$acct on ${_two(at.day)}/12/2026. Total Avail.bal INR '
  '${_rupees(balance)}.00. Dial 1930 to report cyber fraud- Canara Bank',
  at,
  sender: 'VM-CANBNK',
);

IncomingSms _credit(
  int rupees,
  int balance,
  DateTime at, {
  String acct = '111',
}) => smsOf(
  'An amount of INR ${_rupees(rupees)}.00 has been CREDITED to your '
  'account XXX$acct on ${_two(at.day)}/12/2026.Total Avail.bal INR '
  '${_rupees(balance)}.00.- Canara Bank',
  at,
  sender: 'VM-CANBNK',
);

IncomingSms _cardSpend(String kind, int rupees, DateTime at) => smsOf(
  'Thank you for using Canara Bank $kind Card XX9876 for Rs $rupees.00 at '
  'DMART on ${_two(at.day)}-12-26',
  at,
  sender: 'VM-CANBNK',
);

void main() {
  perfTest();
  explainTests();
  late FincyEngine engine;

  // The feature starts counting at the first read: start it before the test
  // messages arrive (they are dated in the past).
  final started = DateTime.utc(2026, 12, 1);

  setUp(() async {
    engine = await openTestEngine();
    await engine.balanceGaps(now: started);
  });
  tearDown(() => engine.close());

  Future<List<BalanceGap>> gaps() => engine.balanceGaps(now: _now);

  test('balances that add up give no gap', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9500, _at(6)),
      _credit(200, 9700, _at(7)),
    ]);
    expect(await gaps(), isEmpty);
  });

  test('each account keeps the newest balance its messages named', () async {
    expect(await engine.accountBalances(), isEmpty);
    await engine.ingest([
      _debit(500, 9500, _at(6)),
      _credit(10000, 10000, _at(5)),
    ]);
    expect(await engine.accountBalances(), {
      ('Canara', '111'): const Paise(950000),
    });
  });

  test('balances are listed with the newest last', () async {
    await engine.ingest([
      _credit(100, 100, _at(5), acct: '2773'),
      _credit(200, 200, _at(6), acct: '773'),
      _credit(300, 400, _at(7), acct: '2773'),
    ]);
    expect((await engine.accountBalances()).keys, [
      ('Canara', '773'),
      ('Canara', '2773'),
    ]);
  });

  test('a missed credit shows as money received', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
    ]);
    final found = await gaps();
    expect(found, hasLength(1));
    final g = found.single;
    expect(g.amount, const Paise(48000));
    expect(g.direction, Direction.credit);
    expect(g.bank, 'Canara');
    expect(g.accountLast4, '111');
    expect(g.from, _at(5));
    expect(g.to, _at(6));
  });

  test('manual entry on the account closes the gap', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
    ]);
    expect(await gaps(), hasLength(1));
    await engine.addManualIncome(
      amount: const Paise(48000),
      occurredAt: _at(5, 15),
      label: 'Ravi',
      bank: 'Canara',
      accountLast4: '111',
    );
    expect(await gaps(), isEmpty);
  });

  test('a missed debit shows as money spent', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9000, _at(6)),
    ]);
    final g = (await gaps()).single;
    expect(g.direction, Direction.debit);
    expect(g.amount, const Paise(50000));
  });

  test('rows of every class count', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9500, _at(6)),
      _credit(200, 9700, _at(7)),
    ]);
    await engine.database.customStatement(
      "UPDATE transactions SET ledger_class = 'transfer'",
    );
    expect(await gaps(), isEmpty);
  });

  test('an app notification with no account explains an equal gap', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(7)),
    ]);
    expect(await gaps(), hasLength(1));
    await engine.ingestNotifications([
      notificationOf(
        title: 'Ravi Kumar paid you ₹480',
        text: 'Tap to see details',
        at: _at(6),
      ),
    ]);
    expect(await gaps(), isEmpty);
  });

  test('a debit card spend explains the drop on the account', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _cardSpend('Debit', 480, _at(6)),
      _debit(500, 9020, _at(7)),
    ]);
    expect(await gaps(), isEmpty);
  });

  test('a credit card spend never explains a drop', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _cardSpend('Credit', 480, _at(6)),
      _debit(500, 9020, _at(7)),
    ]);
    expect((await gaps()).single.amount, const Paise(48000));
  });

  test('opposite gaps back to back are noise', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
      _debit(500, 9000, _at(7)),
    ]);
    expect(await gaps(), isEmpty);
  });

  test('gaps older than 90 days and under 1 rupee are not shown', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9500, _at(6)),
      // 50 paise short.
      smsOf(
        'An amount of INR 100.00 has been DEBITED to your account XXX111 on '
        '07/12/2026. Total Avail.bal INR 9399.50. Dial 1930 to report cyber '
        'fraud- Canara Bank',
        _at(7),
        sender: 'VM-CANBNK',
      ),
    ]);
    expect(await gaps(), isEmpty);
    await engine.ingest([_debit(100, 9000, _at(8))]);
    expect(await gaps(), hasLength(1));
    expect(
      await engine.balanceGaps(now: _at(8).add(const Duration(days: 91))),
      isEmpty,
    );
  });

  test('a dismissed gap stays hidden', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
    ]);
    await engine.dismissBalanceGap((await gaps()).single);
    expect(await gaps(), isEmpty);
  });

  test('takeUnnotifiedBalanceGaps returns each gap once', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
    ]);
    expect(await engine.takeUnnotifiedBalanceGaps(now: _now), hasLength(1));
    expect(await engine.takeUnnotifiedBalanceGaps(now: _now), isEmpty);
    await engine.ingest([_debit(100, 9000, _at(8))]);
    expect(await engine.takeUnnotifiedBalanceGaps(now: _now), hasLength(1));
  });

  test('history before the feature started is never shown', () async {
    final fresh = await openTestEngine();
    addTearDown(fresh.close);
    await fresh.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
    ]);
    // The first read sets the start to its own now.
    expect(await fresh.balanceGaps(now: _at(10)), isEmpty);
    expect(await fresh.balanceGaps(now: _now), isEmpty);
    await fresh.ingest([
      _debit(100, 9400, _at(11)),
      _debit(100, 9000, _at(12)),
    ]);
    final g = (await fresh.balanceGaps(now: _now)).single;
    expect(g.to, _at(12));
  });

  test('only the newest gap is shown', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
      _debit(100, 9000, _at(8)),
    ]);
    final found = await gaps();
    expect(found, hasLength(1));
    expect(found.single.to, _at(8));
    expect(found.single.direction, Direction.debit);
  });

  test(
    'after the newest is dismissed, an older one does not come back',
    () async {
      await engine.ingest([
        _credit(10000, 10000, _at(5)),
        _debit(500, 9980, _at(6)),
        _debit(100, 9000, _at(8)),
      ]);
      await engine.dismissBalanceGap((await gaps()).single);
      expect(await gaps(), isEmpty);
    },
  );

  test('after the newest is closed by an added entry, an older one does '
      'not come back', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
      _debit(100, 9000, _at(8)),
    ]);
    final newest = (await gaps()).single;
    await engine.addManualExpense(
      amount: newest.amount,
      occurredAt: _at(8, 5),
      label: 'Rent',
      bank: 'Canara',
      accountLast4: '111',
    );
    expect(await gaps(), isEmpty);
  });

  test('deleting an "Add it" entry brings its gap back while newest', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
    ]);
    final gap = (await gaps()).single;
    final id = await engine.addManualIncome(
      amount: gap.amount,
      occurredAt: _at(5, 15),
      label: 'Ravi',
      bank: 'Canara',
      accountLast4: '111',
    );
    expect(await gaps(), isEmpty);
    expect(await engine.deleteManualEntry(id), DeleteEntryResult.deleted);
    expect((await gaps()).single.toEventId, gap.toEventId);
  });

  test('deleting an entry does not bring back a gap below the floor', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
    ]);
    final old = (await gaps()).single;
    final id = await engine.addManualIncome(
      amount: old.amount,
      occurredAt: _at(5, 15),
      label: 'Ravi',
      bank: 'Canara',
      accountLast4: '111',
    );
    await engine.ingest([_debit(100, 9000, _at(8))]);
    final newest = (await gaps()).single;
    await engine.dismissBalanceGap(newest);
    expect(await engine.deleteManualEntry(id), DeleteEntryResult.deleted);
    expect(await gaps(), isEmpty);
  });

  test('a newer gap shows after the floor', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
    ]);
    await engine.dismissBalanceGap((await gaps()).single);
    expect(await gaps(), isEmpty);
    await engine.ingest([_debit(100, 9000, _at(8))]);
    expect((await gaps()).single.to, _at(8));
  });

  test('the alert names the same single gap', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(6)),
      _debit(100, 9000, _at(8)),
    ]);
    final shown = (await gaps()).single;
    final told = await engine.takeUnnotifiedBalanceGaps(now: _now);
    expect(told, hasLength(1));
    expect(told.single.toEventId, shown.toEventId);
  });

  test(
    'an older gap with a later id stays hidden (order is by time)',
    () async {
      // Account 222's gap is newer by time but has the lower event id.
      await engine.ingest([
        _credit(5000, 5000, _at(5), acct: '222'),
        _debit(100, 4000, _at(8), acct: '222'),
      ]);
      final shown = (await gaps()).single;
      expect(shown.to, _at(8));
      await engine.dismissBalanceGap(shown);
      await engine.ingest([
        _credit(10000, 10000, _at(5)),
        _debit(500, 9980, _at(6)),
      ]);
      expect(await gaps(), isEmpty);
      expect(await engine.takeUnnotifiedBalanceGaps(now: _now), isEmpty);
    },
  );

  test('a gap with the same time and a later id still shows', () async {
    await engine.ingest([
      _credit(5000, 5000, _at(5), acct: '222'),
      _debit(100, 4000, _at(8), acct: '222'),
    ]);
    expect(await engine.takeUnnotifiedBalanceGaps(now: _now), hasLength(1));
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _debit(500, 9980, _at(8)),
    ]);
    final told = await engine.takeUnnotifiedBalanceGaps(now: _now);
    expect(told.single.accountLast4, '111');
    expect(await engine.takeUnnotifiedBalanceGaps(now: _now), isEmpty);
  });

  test('other accounts do not mix', () async {
    await engine.ingest([
      _credit(10000, 10000, _at(5)),
      _credit(5000, 5000, _at(5, 11), acct: '222'),
      _debit(500, 9500, _at(6)),
      _debit(100, 4900, _at(6, 11), acct: '222'),
      _credit(200, 9700, _at(7)),
    ]);
    expect(await gaps(), isEmpty);
  });
}

void perfTest() {
  group('a run of gaps that cancels out is ordering noise', () {
    final t = DateTime.utc(2026, 12, 12);
    List<BalanceGap> run(List<(int minutes, int balance)> points) =>
        findBalanceGaps(
          [
            for (var i = 0; i < points.length; i++)
              BalanceSnapshot(
                eventId: i + 1,
                bank: 'Canara',
                accountLast4: '111',
                at: t.add(Duration(minutes: points[i].$1)),
                balance: Paise(points[i].$2),
              ),
          ],
          const [],
          {},
          t.add(const Duration(days: 1)),
          isUnknownBank: (_) => false,
          sameBank: (a, b) => a == b,
        );

    test('three gaps summing to zero within an hour are all hidden', () {
      // +500, -700, +200 (rupees x 100): sums to zero in 30 minutes.
      expect(
        run([(0, 100000), (10, 150000), (20, 80000), (30, 100000)]),
        isEmpty,
      );
    });

    test('the same run spread over more than an hour is shown', () {
      expect(
        run([(0, 100000), (30, 150000), (60, 80000), (90, 100000)]),
        hasLength(3),
      );
    });

    test('a run that does not sum to zero is shown', () {
      expect(
        run([(0, 100000), (10, 150000), (20, 80000), (30, 110000)]),
        hasLength(3),
      );
    });

    test('a clean pair in the middle breaks the run', () {
      // +500, 0, -500 are separate: the zero gap sits between them.
      final found = run([
        (0, 100000),
        (10, 150000),
        (20, 150000),
        (30, 100000),
      ]);
      expect(found, hasLength(2));
    });
  });

  test('a row linked to the first message is not counted in the window', () {
    final t = DateTime.utc(2026, 12, 1);
    BalanceSnapshot snap(int id, int hours, int bal) => BalanceSnapshot(
      eventId: id,
      bank: 'Canara',
      accountLast4: '111',
      at: t.add(Duration(hours: hours)),
      balance: Paise(bal),
    );
    final found = findBalanceGaps(
      [snap(1, 0, 100000), snap(2, 2, 100000)],
      [
        LedgerMove(
          signed: const Paise(20000),
          bank: 'Canara',
          accountLast4: '111',
          at: t.add(const Duration(hours: 1)),
          eventIds: const {1},
        ),
      ],
      {},
      t.add(const Duration(days: 1)),
      isUnknownBank: (_) => false,
      sameBank: (a, b) => a == b,
    );
    expect(found, isEmpty);
  });

  test('thousands of snapshots and moves are read in bounded time', () {
    final t0 = DateTime.utc(2026, 1, 1);
    final snaps = <BalanceSnapshot>[];
    final moves = <LedgerMove>[];
    var bal = 1000000;
    for (var i = 0; i < 4000; i++) {
      final at = t0.add(Duration(hours: i));
      final amt = (i.isEven ? 1 : -1) * 500;
      bal += amt;
      moves.add(
        LedgerMove(
          signed: Paise(amt),
          bank: 'Canara',
          accountLast4: '111',
          at: at,
          eventIds: {i},
        ),
      );
      moves.add(
        LedgerMove(
          signed: const Paise(7),
          bank: 'Canara',
          accountLast4: '999',
          at: at,
          eventIds: const {},
        ),
      );
      // Every 1000th message hides 480 of money.
      if (i % 1000 == 999) bal += 48000;
      snaps.add(
        BalanceSnapshot(
          eventId: i,
          bank: 'Canara',
          accountLast4: '111',
          at: at,
          balance: Paise(bal),
        ),
      );
    }
    final sw = Stopwatch()..start();
    final found = findBalanceGaps(
      snaps,
      moves,
      {},
      t0.add(const Duration(hours: 4000)),
      isUnknownBank: (_) => false,
      sameBank: (a, b) => a == b,
    );
    expect(sw.elapsed, lessThan(const Duration(seconds: 5)));
    // Only the three inside the 90 day window are shown.
    expect(found, hasLength(3));
    expect(found.every((g) => g.amount == const Paise(48000)), isTrue);
  });
}

/// Which payments may explain a drop (audit #33). Amounts are in paise.
void explainTests() {
  final t = DateTime.utc(2026, 12, 1);
  BalanceSnapshot snap(
    int id,
    int hours,
    int balance, {
    String bank = 'Canara',
    String acct = '111',
  }) => BalanceSnapshot(
    eventId: id,
    bank: bank,
    accountLast4: acct,
    at: t.add(Duration(hours: hours)),
    balance: Paise(balance),
  );
  LedgerMove move(
    int signed, {
    String bank = 'Canara',
    String? acct,
    bool debitCard = false,
    bool creditCard = false,
  }) => LedgerMove(
    signed: Paise(signed),
    bank: bank,
    accountLast4: acct,
    at: t.add(const Duration(hours: 1)),
    eventIds: const {},
    debitCard: debitCard,
    creditCard: creditCard,
  );
  List<int> run(List<BalanceSnapshot> snaps, List<LedgerMove> moves) => [
    for (final g in findBalanceGaps(
      snaps,
      moves,
      {},
      t.add(const Duration(days: 1)),
      isUnknownBank: (b) => b == 'App',
      sameBank: (a, b) =>
          a == b || {a, b}.every({'SBI', 'State Bank'}.contains),
    ))
      g.amount.value,
  ];
  final drop = [snap(1, 0, 100000), snap(2, 2, 50000)];

  group('payments that may explain a drop', () {
    test('a drop with no candidate payment is reported', () {
      expect(run(drop, []), [50000]);
      expect(run(drop, [move(-50000, bank: 'HDFC')]), [50000]);
    });

    test('a debit card payment under the card ending explains it', () {
      expect(run(drop, [move(-50000, acct: '9876', debitCard: true)]), isEmpty);
      expect(run(drop, [move(-50000, acct: '9876')]), [50000]);
    });

    test('a credit card payment never explains it', () {
      expect(run(drop, [move(-50000, creditCard: true)]), [50000]);
    });

    test('two names of one bank are one bank', () {
      final snaps = [
        snap(1, 0, 100000, bank: 'SBI'),
        snap(2, 2, 50000, bank: 'State Bank'),
      ];
      expect(run(snaps, []), [50000]);
      expect(
        run(snaps, [move(-50000, bank: 'State Bank', acct: '111')]),
        isEmpty,
      );
      expect(run(snaps, [move(-50000, bank: 'SBI')]), isEmpty);
    });

    test('several payments together explain it', () {
      expect(
        run(drop, [
          move(-30000),
          move(-25000, bank: 'App'),
          move(5000),
          move(-700),
        ]),
        isEmpty,
      );
      expect(run(drop, [move(-30000), move(-10000)]), [50000]);
    });

    test('one payment does not explain two drops', () {
      final snaps = [
        ...drop,
        snap(3, 0, 80000, acct: '222'),
        snap(4, 2, 30000, acct: '222'),
      ];
      expect(run(snaps, [move(-50000)]), [50000]);
      expect(run(snaps, [move(-50000, acct: '9876', debitCard: true)]), [
        50000,
      ]);
      expect(run(snaps, [move(-50000), move(-50000)]), isEmpty);
    });

    test('a card ending that is a tracked account counts only there', () {
      final snaps = [
        ...drop,
        snap(3, 0, 80000, acct: '222'),
        snap(4, 2, 30000, acct: '222'),
      ];
      expect(run(snaps, [move(-50000, acct: '222', debitCard: true)]), [50000]);
    });

    test('past the candidate cap: silent only if they could add up', () {
      expect(run(drop, [for (var i = 0; i < 40; i++) move(-3000)]), isEmpty);
      expect(run(drop, [for (var i = 0; i < 40; i++) move(-100)]), [50000]);
    });
  });
}
