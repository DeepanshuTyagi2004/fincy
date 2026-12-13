import 'package:fincy_engine/fincy_engine.dart';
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

void main() {
  late FincyEngine engine;

  setUp(() async => engine = await openTestEngine());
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
