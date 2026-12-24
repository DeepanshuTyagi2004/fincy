import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/budgets/budgets.dart' show suggestBudget;
import 'package:test/test.dart';

import 'support.dart';

/// A UTC instant at noon IST.
DateTime _ist(int year, int month, int day, {int hour = 12}) =>
    DateTime.utc(year, month, day, hour - 5, -30);

/// 9 December 2026, IST.
final _now = _ist(2026, 12, 9);

void main() {
  late FincyEngine engine;

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  Future<int> spend(int rupees, DateTime at) => engine.addManualExpense(
    amount: Paise(rupees * 100),
    occurredAt: at,
    label: 'Shop',
  );

  Future<(int, int)?> suggestion() async {
    final s = await engine.suggestedBudget(now: _now);
    return s == null ? null : (s.amount.value ~/ 100, s.months);
  }

  test('a category counts only what was spent in it', () async {
    await engine.addManualExpense(
      amount: const Paise(200000),
      occurredAt: _ist(2026, 11, 1),
      label: 'Shop',
      category: 'food',
    );
    await spend(9000, _ist(2026, 11, 2));
    final food = await engine.suggestedBudget(now: _now, category: 'food');
    expect((food!.amount.value, food.months), (200000, 1));
    expect(
      await engine.suggestedBudget(now: _now, category: 'transport'),
      isNull,
    );
  });

  test('nothing stored gives no suggestion', () async {
    expect(await suggestion(), isNull);
  });

  test('the current month alone gives no suggestion', () async {
    await spend(30000, _ist(2026, 12, 1));
    expect(await suggestion(), isNull);
  });

  test('the median of the last three complete months, rounded up', () async {
    await spend(90000, _ist(2026, 8, 1)); // older than three months
    await spend(41000, _ist(2026, 9, 2));
    await spend(44200, _ist(2026, 10, 2));
    await spend(52000, _ist(2026, 11, 2));
    await spend(500000, _ist(2026, 12, 2)); // the current month
    expect(await suggestion(), (45000, 3));
  });

  test('two months give their middle; below ₹20,000 steps by ₹500', () async {
    await spend(12100, _ist(2026, 10, 2));
    await spend(13000, _ist(2026, 11, 2));
    expect(await suggestion(), (13000, 2));
  });

  test('half a paisa over a step still rounds up', () {
    final s = suggestBudget(const [Paise(50000), Paise(50001)])!;
    expect(s.amount, const Paise(100000));
  });

  test('a round median is not rounded further', () async {
    await spend(19500, _ist(2026, 11, 2));
    expect(await suggestion(), (19500, 1));
  });

  test('from ₹20,000 the step is ₹1,000', () async {
    await spend(20001, _ist(2026, 11, 2));
    expect(await suggestion(), (21000, 1));
  });

  test('a first month that starts late is partial and left out', () async {
    await spend(1000, _ist(2026, 10, 6, hour: 0));
    expect(await suggestion(), isNull);
    await spend(8000, _ist(2026, 11, 2));
    expect(await suggestion(), (8000, 1));
  });

  test('a first month that starts by the 5th IST is used', () async {
    // 23:00 IST on the 5th.
    await spend(1000, _ist(2026, 11, 5, hour: 23));
    expect(await suggestion(), (1000, 1));
  });

  test('month edges are IST: late UTC of the 30th is December', () async {
    await spend(1000, _ist(2026, 11, 1, hour: 0));
    await spend(7000, _ist(2026, 12, 1, hour: 0));
    expect(await suggestion(), (1000, 1));
  });

  test('a month without spend does not count', () async {
    await engine.addManualIncome(
      amount: const Paise(5000000),
      occurredAt: _ist(2026, 10, 1),
      label: 'Pay',
    );
    expect(await suggestion(), isNull);
    await spend(3000, _ist(2026, 11, 2));
    expect(await suggestion(), (3000, 1));
  });

  test('spend is what budgets count: not excluded or transfers', () async {
    await spend(4000, _ist(2026, 11, 2));
    final excluded = await spend(9000, _ist(2026, 11, 3));
    await engine.setExcluded(excluded, excluded: true);
    final moved = await spend(9000, _ist(2026, 11, 4));
    await engine.setTransfer(moved, isTransfer: true);
    await engine.setBudget(monthlyPaise: 100);
    final spent = (await engine.budgetUsage(2026, 11)).single.spent;
    expect((await engine.suggestedBudget(now: _now))!.amount, spent);
  });

  test('the year turns over', () async {
    await spend(2000, _ist(2026, 12, 2));
    final s = await engine.suggestedBudget(now: _ist(2027, 1, 3));
    expect(s!.amount, const Paise(200000));
  });
}
