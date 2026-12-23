import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor, Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart' show ScanIntentsCompanion;
import 'package:test/test.dart';

import 'support.dart';

final class _Counter extends QueryInterceptor {
  int selects = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    selects++;
    return super.runSelect(executor, statement, args);
  }
}

void main() {
  late FincyEngine engine;
  // Wednesday 2026-12-23, 12:00 IST.
  final now = DateTime.utc(2026, 12, 23, 6, 30);

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  Future<void> spend(
    int rupees,
    DateTime at,
    String label, [
    String category = 'food',
  ]) => engine.addManualExpense(
    amount: Paise(rupees * 100),
    occurredAt: at,
    label: label,
    category: category,
  );

  Future<CustomBudgetUsage> only() async =>
      (await engine.customBudgetUsage(now)).single;

  test('week starts on Monday in IST and counts a payment once', () async {
    // Monday 00:10 IST, and Sunday 23:50 IST before it.
    await spend(100, DateTime.utc(2026, 12, 20, 18, 40), 'Chaayos');
    await spend(999, DateTime.utc(2026, 12, 20, 18, 20), 'Chaayos');
    await spend(50, now, 'Ravi  Kumar', 'transport');
    await spend(7, now, 'Elsewhere', 'shopping');
    await engine.saveCustomBudget(
      name: ' Eating out ',
      amount: const Paise(20000),
      period: BudgetPeriod.week,
      categories: ['food/cafe'],
      payees: ['CHAAYOS', 'ravi kumar'],
    );
    final u = await only();
    expect(u.budget.name, 'Eating out');
    expect(u.budget.categories, ['food']);
    expect(u.budget.payees, ['chaayos', 'ravi kumar']);
    expect(u.firstDay, DateTime.utc(2026, 12, 21));
    expect(u.lastDay, DateTime.utc(2026, 12, 27));
    expect(u.spent.value, 15000);
    expect(u.remaining.value, 5000);
    expect(u.isOver, isFalse);
    expect(u.daysLeft, 5);
    expect([for (final p in u.perDay) p.value], [10000, 0, 5000, 0, 0, 0, 0]);
  });

  test('month and fixed dates, past and future', () async {
    await spend(10, DateTime.utc(2026, 11, 30, 18, 31), 'a');
    await engine.saveCustomBudget(
      name: 'month',
      amount: const Paise(500),
      period: BudgetPeriod.month,
      categories: ['food'],
    );
    var u = await only();
    expect(
      (u.firstDay, u.lastDay),
      (DateTime.utc(2026, 12), DateTime.utc(2026, 12, 31)),
    );
    expect((u.spent.value, u.daysLeft, u.perDay.length), (1000, 9, 31));
    expect(u.isOver, isTrue);

    final id = u.budget.id;
    Future<void> dates(DateTime first, DateTime last) =>
        engine.saveCustomBudget(
          id: id,
          name: 'trip',
          amount: const Paise(500),
          period: BudgetPeriod.dates,
          firstDay: first,
          lastDay: last,
          categories: ['food'],
        );
    await dates(DateTime.utc(2026, 12), DateTime.utc(2026, 12));
    u = await only();
    expect((u.spent.value, u.daysLeft, u.isFinished), (1000, 0, true));

    await dates(DateTime.utc(2027, 1, 1), DateTime.utc(2027, 1, 3));
    u = await only();
    expect(
      (u.spent.value, u.daysLeft, u.budget.period),
      (0, 3, BudgetPeriod.dates),
    );
  });

  test('bad input is refused', () async {
    Future<int> save({
      int? id,
      String name = 'n',
      int paise = 1,
      BudgetPeriod period = BudgetPeriod.week,
      List<String> categories = const ['food'],
      DateTime? first,
      DateTime? last,
    }) => engine.saveCustomBudget(
      id: id,
      name: name,
      amount: Paise(paise),
      period: period,
      categories: categories,
      firstDay: first,
      lastDay: last,
    );
    await expectLater(save(name: ' '), throwsArgumentError);
    await expectLater(save(paise: 0), throwsArgumentError);
    await expectLater(save(categories: []), throwsArgumentError);
    await expectLater(save(id: 99), throwsArgumentError);
    await expectLater(save(period: BudgetPeriod.dates), throwsArgumentError);
    await expectLater(
      save(
        period: BudgetPeriod.dates,
        first: DateTime.utc(2026, 2, 2),
        last: DateTime.utc(2026, 2, 1),
      ),
      throwsArgumentError,
    );
    expect(await engine.customBudgets(), isEmpty);
    expect(await engine.customBudgetUsage(now), isEmpty);
  });

  test('a payee named only by the matched scan counts', () async {
    await spend(100, now, 'Cash');
    final id = (await engine.watchLedger().first).single.id;
    await engine.database
        .into(engine.database.scanIntents)
        .insert(
          ScanIntentsCompanion.insert(
            pa: 'chai@okbank',
            scannedAt: now,
            matchedTxnId: Value(id),
          ),
        );
    await engine.saveCustomBudget(
      name: 'n',
      amount: const Paise(10000),
      period: BudgetPeriod.month,
      payees: ['chai@okbank'],
    );
    expect((await only()).spent.value, 10000);
  });

  test('a split counts only the share; delete and wipe', () async {
    await spend(100, now, 'Chaayos');
    final id = (await engine.watchLedger().first).single.id;
    await engine.setSplitShare(id, splitId: 's', myShare: const Paise(2500));
    final budget = await engine.saveCustomBudget(
      name: 'n',
      amount: const Paise(10000),
      period: BudgetPeriod.month,
      payees: ['chaayos'],
    );
    expect((await only()).spent.value, 2500);
    await engine.deleteCustomBudget(budget);
    expect(await engine.customBudgets(), isEmpty);
    await engine.saveCustomBudget(
      name: 'n',
      amount: const Paise(1),
      period: BudgetPeriod.week,
      categories: ['food'],
    );
    await engine.wipe();
    expect(await engine.customBudgets(), isEmpty);
  });

  test('a renamed category stays; a deleted one moves to its target', () async {
    final mine = await engine.createCategory(
      name: 'Goa',
      icon: 'x',
      colorIndex: 0,
    );
    await spend(10, now, 'a', mine.id);
    await engine.saveCustomBudget(
      name: 'n',
      amount: const Paise(5000),
      period: BudgetPeriod.month,
      categories: [mine.id, 'food'],
    );
    await engine.updateCategory(
      mine.id,
      name: 'Trip',
      icon: 'x',
      colorIndex: 0,
    );
    expect((await only()).spent.value, 1000);
    await engine.deleteCategory(mine.id, moveTo: 'food');
    final u = await only();
    expect(u.budget.categories, ['food']);
    expect(u.spent.value, 1000);
  });

  test('30 budgets cost the same queries as one', () async {
    final counter = _Counter();
    final counted = await FincyEngine.open(
      executor: NativeDatabase.memory().interceptWith(counter),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
    addTearDown(counted.close);
    Future<void> budget(int n) => counted.saveCustomBudget(
      name: 'b$n',
      amount: const Paise(100000),
      period: BudgetPeriod.dates,
      // Ranges apart from each other: each still sees only its own days.
      firstDay: DateTime.utc(2026, n % 12 + 1),
      lastDay: DateTime.utc(2026, n % 12 + 1, 28),
      categories: ['food'],
    );
    await counted.addManualExpense(
      amount: const Paise(500),
      occurredAt: DateTime.utc(2026, 3, 10),
      label: 'a',
      category: 'food',
    );
    Future<(int, Map<String, int>)> read() async {
      counter.selects = 0;
      final usage = await counted.customBudgetUsage(now);
      return (
        counter.selects,
        {for (final u in usage) u.budget.name: u.spent.value},
      );
    }

    await budget(2);
    final (one, spent) = await read();
    expect(spent, {'b2': 500});
    for (var n = 0; n < 30; n++) {
      if (n != 2) await budget(n);
    }
    final (thirty, all) = await read();
    expect(thirty, one);
    expect(all, {for (var n = 0; n < 30; n++) 'b$n': n % 12 == 2 ? 500 : 0});
  });

  Future<Map<String, int>> spentByName() async => {
    for (final u in await engine.customBudgetUsage(now))
      u.budget.name: u.spent.value,
  };

  Future<void> budgets({required String payee}) async {
    await engine.saveCustomBudget(
      name: 'category',
      amount: const Paise(100000),
      period: BudgetPeriod.month,
      categories: ['food'],
    );
    await engine.saveCustomBudget(
      name: 'payee',
      amount: const Paise(100000),
      period: BudgetPeriod.month,
      payees: [payee],
    );
  }

  test('a linked copy counts once, and again once unlinked', () async {
    await spend(100, now, 'Chaayos');
    await spend(100, now, 'Chaayos');
    await budgets(payee: 'chaayos');
    expect(await spentByName(), {'category': 20000, 'payee': 20000});
    final [a, b] = [for (final e in await engine.watchLedger().first) e.id];
    final linked = (await engine.linkSamePayment(a, b))!;
    expect(await spentByName(), {'category': 10000, 'payee': 10000});
    await engine.unlinkSamePayment(linked.copyId);
    expect(await spentByName(), {'category': 20000, 'payee': 20000});
  });

  test('the cash part of a split share counts with its payment', () async {
    await spend(500, now, 'Barbeque Nation');
    final id = (await engine.watchLedger().first).single.id;
    await engine.setSplitShare(
      id,
      splitId: 's',
      myShare: const Paise(60000),
      splitAmount: const Paise(80000),
    );
    final cash = (await engine.watchLedger().first).singleWhere(
      (e) => e.cashPartOf == id,
    );
    expect(cash.amount.value, 10000);
    await budgets(payee: 'barbeque nation');
    final month = (await engine.monthSummary(2026, 12)).spend.value;
    expect(month, 60000);
    expect(await spentByName(), {'category': month, 'payee': month});
  });
}
