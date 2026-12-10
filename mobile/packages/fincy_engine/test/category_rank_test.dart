import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/classify/merchants.dart' show categoryKeys;
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final now = DateTime.utc(2026, 12, 10, 6);
  DateTime daysAgo(int d) => DateTime.utc(2026, 12, 10 - d, 6);

  LedgerEntry e(
    int id,
    String category, {
    CategorySource source = CategorySource.userTxn,
    int ago = 1,
    LedgerClass cls = LedgerClass.spend,
    bool excluded = false,
    GroupStatus? groupStatus,
    GroupRole? groupRole,
  }) => LedgerEntry(
    id: id,
    amount: Paise(10000),
    direction: Direction.debit,
    ledgerClass: cls,
    occurredAt: daysAgo(ago),
    bank: 'HDFC',
    method: PaymentMethod.upi,
    category: category,
    categorySource: source,
    excluded: excluded,
    groupStatus: groupStatus,
    groupRole: groupRole,
  );

  List<String> rank(List<LedgerEntry> entries, [Iterable<String>? keys]) =>
      rankCategoriesByUse(
        entries: entries,
        categoryKeys: keys ?? categoryKeys,
        now: now,
      );

  test('empty history keeps the default order', () {
    expect(rank([]), categoryKeys.toList());
  });

  test('the category the user chose more often comes first', () {
    expect(rank([e(1, 'fuel'), e(2, 'fuel'), e(3, 'health')]).take(3), [
      'fuel',
      'health',
      'food',
    ]);
  });

  test('a recent choice outweighs older ones', () {
    final r = rank([
      e(1, 'health', ago: 100),
      e(2, 'health', ago: 100),
      e(3, 'travel', ago: 1),
    ]);
    expect(r.indexOf('travel'), lessThan(r.indexOf('health')));
  });

  test('a choice older than 180 days no longer counts', () {
    expect(rank([e(1, 'travel', ago: 200)]), categoryKeys.toList());
  });

  test('own choices beat automatic ones, then spend count breaks ties', () {
    final r = rank([
      e(1, 'fuel', source: CategorySource.merchant),
      e(2, 'fuel', source: CategorySource.merchant),
      e(3, 'health'),
      e(4, 'travel', source: CategorySource.merchant),
    ]);
    expect(r.take(3), ['health', 'fuel', 'travel']);
  });

  test('a user rule counts as a choice', () {
    final r = rank([e(1, 'health', source: CategorySource.userRule)]);
    expect(r.first, 'health');
  });

  test('spend older than 90 days does not break ties', () {
    final r = rank([
      e(1, 'fuel', source: CategorySource.merchant, ago: 120),
      e(2, 'health', source: CategorySource.merchant, ago: 5),
    ]);
    expect(r.first, 'health');
  });

  test('equal use falls back to the default order', () {
    expect(rank([e(1, 'travel'), e(2, 'fuel')]).take(2), ['fuel', 'travel']);
  });

  test('deleted categories are excluded and never ranked', () {
    final r = rank([e(1, 'ghost'), e(2, 'ghost'), e(3, 'fuel')]);
    expect(r.contains('ghost'), isFalse);
    expect(r.first, 'fuel');
  });

  test('custom keys are ranked like built-in ones', () {
    final r = rank([e(1, 'cat_x')], [...categoryKeys, 'cat_x']);
    expect(r.first, 'cat_x');
  });

  test('uncategorised, excluded, income and clubbed members are ignored', () {
    final r = rank([
      e(1, 'health', source: CategorySource.none),
      e(2, 'health', excluded: true),
      e(3, 'health', cls: LedgerClass.income),
      e(
        4,
        'health',
        groupStatus: GroupStatus.clubbed,
        groupRole: GroupRole.member,
      ),
    ]);
    expect(r, categoryKeys.toList());
  });

  test('a future-dated payment counts as today', () {
    expect(rank([e(1, 'health', ago: -2)]).first, 'health');
  });

  group('watchCategoryRanking', () {
    late FincyEngine engine;
    setUp(() async => engine = await openTestEngine());
    tearDown(() => engine.close());

    test('lists built-in keys and a new custom category', () async {
      expect(await engine.watchCategoryRanking().first, categoryKeys.toList());
      final made = await engine.createCategory(
        name: 'Pets',
        icon: 'pets',
        colorIndex: 0,
      );
      final r = await engine
          .watchCategoryRanking(now: () => now)
          .firstWhere((r) => r.contains(made.id));
      expect(r.length, categoryKeys.length + 1);
    });
  });
}
