import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/transaction/payment_detail_parts.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/features/budgets/budget_providers.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/premium/trends_data.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/transactions/transaction_filter.dart';
import 'package:fincy/widgets/chart_tap.dart';
import 'package:fincy/widgets/drag_line_chart.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy/features/insights/compare_periods.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/entries.dart';
import '../support/premium_support.dart';
import '../support/shell_harness.dart';

const _tall = Size(390, 2000);
final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);

/// The route the app is showing now.
String _where(WidgetTester tester) =>
    GoRouterState.of(tester.element(find.byType(Scaffold).last)).uri.toString();

Future<void> _open(
  WidgetTester tester,
  String path, {
  List<Override> overrides = const [],
  Size size = const Size(390, 844),
}) async {
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    initialLocation: path,
    reducedMotion: true,
    size: size,
    overrides: overrides,
  );
}

/// A tap at [fx], [fy] (0 to 1) across the one [ChartTap] on screen.
Future<void> _tapChart(WidgetTester tester, double fx, double fy) async {
  final r = tester.getRect(find.byType(ChartTap));
  await tester.tapAt(Offset(r.left + r.width * fx, r.top + r.height * fy));
  await tester.pumpAndSettle();
}

HabitsData _habits({AfterSalary? afterSalary}) => HabitsData(
  heat: [
    for (var d = 0; d < 7; d++)
      [for (var b = 0; b < 12; b++) Paise(d == 4 && b == 7 ? 4000 : 700)],
  ],
  peak: (weekday: 5, band: 7, category: 'food'),
  afterSalary: afterSalary,
  medianPayment: const Paise(18000),
  peoplePercent: 32,
  biggestDay: (weekday: 6, percent: 31),
);

List<Override> _habitsOverrides() => [
  habitsProvider.overrideWith((ref) async => _habits()),
  patternsProvider.overrideWith((ref) => Stream.value(const [])),
];

CompareResult _compare() {
  PeriodSummary sum(int spend) => PeriodSummary(
    spend: Paise(spend),
    income: const Paise(0),
    count: 1,
    byCategory: {'food': Paise(spend)},
    byDay: [Paise(spend), Paise(spend ~/ 2), Paise(spend)],
    settled: true,
  );
  final range = (
    fromUtc: DateTime.utc(2026, 12, 1),
    toUtc: DateTime.utc(2026, 12, 4),
  );
  return CompareResult(
    comparison: Comparison(
      a: sum(300),
      b: sum(200),
      categoryDeltas: const {'food': Paise(100)},
    ),
    a: range,
    b: [range],
  );
}

void main() {
  test('slotOf splits an extent and snaps outside taps to the edge', () {
    expect(slotOf(0, 100, 4), 0);
    expect(slotOf(49, 100, 4), 1);
    expect(slotOf(99, 100, 4), 3);
    expect(slotOf(-5, 100, 4), 0);
    expect(slotOf(100, 100, 4), 3);
  });

  group('tap opens', () {
    shellTest('a habits grid cell opens that weekday and part of the day', (
      tester,
    ) async {
      await _open(tester, Routes.insightsHabits, overrides: _habitsOverrides());
      // Wednesday, noon.
      await tester.tap(find.byKey(const ValueKey('heat-3-1')));
      await tester.pumpAndSettle();
      expect(
        _where(tester),
        periodListRoute(
          heatmapRange(DateTime.utc(2026, 12, 9, 6)),
          weekday: 3,
          insight: const InsightFilters(dayPart: DayPart.afternoon),
        ),
      );
    });

    shellTest('a habits grid cell is a button for a screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, Routes.insightsHabits, overrides: _habitsOverrides());
      tester.semantics.tap(
        find.semantics.byPredicate(
          (n) => n.label.startsWith('Friday, Evening'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_where(tester), contains('weekday=5'));
      semantics.dispose();
    });

    shellTest('the trends line and its row open the calendar of that month', (
      tester,
    ) async {
      final rig = await PremiumRig.create();
      await _open(
        tester,
        Routes.trends,
        overrides: [
          ...rig.screenOverrides(),
          _premium,
          trendsProvider.overrideWith(
            (ref) async => [
              for (var i = 0; i < 12; i++)
                (
                  year: 2026,
                  month: i + 1,
                  spend: Paise((i + 1) * 10000),
                  income: const Paise(0),
                ),
            ],
          ),
        ],
      );
      // A tap at the start of the line picks January; its row opens it.
      final line = tester.getRect(find.byType(DragLineChart).first);
      await tester.tapAt(line.centerLeft + const Offset(1, 0));
      await tester.pumpAndSettle();
      final open = find.byKey(const ValueKey('trends-open-month'));
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(_where(tester), Routes.calendarOf(2026, 1));
    });

    shellTest('a screen reader opens trends, a day and a payee strip', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rig = await PremiumRig.create();
      await _open(
        tester,
        Routes.trends,
        overrides: [
          ...rig.screenOverrides(),
          _premium,
          trendsProvider.overrideWith(
            (ref) async => [
              for (var i = 0; i < 12; i++)
                (
                  year: 2026,
                  month: i + 1,
                  spend: Paise((i + 1) * 10000),
                  income: const Paise(0),
                ),
            ],
          ),
        ],
      );
      tester.semantics.tap(
        find.semantics.byPredicate((n) => n.label.startsWith('Open December')),
      );
      await tester.pumpAndSettle();
      expect(_where(tester), Routes.calendarOf(2026, 12));
      semantics.dispose();
    });

    shellTest('a screen reader opens a compare day', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(
        tester,
        '/insights/compare',
        overrides: [
          compareProvider.overrideWith((ref, query) async => _compare()),
        ],
      );
      // Stepping the chart picks a day; its row opens it.
      tester.semantics.performAction(
        find.semantics.byPredicate(
          (n) => n.label.startsWith('Spending so far'),
        ),
        SemanticsAction.decrease,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('compare-day')));
      await tester.pumpAndSettle();
      expect(_where(tester), Routes.calendarOf(2026, 12, day: 2));
      semantics.dispose();
    });

    shellTest('a screen reader opens the payments of the payee strip', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(
        tester,
        '/txn/1',
        overrides: [
          ledgerOf([entry(id: 1, at: DateTime.utc(2026, 11, 10, 6))]),
        ],
      );
      tester.semantics.tap(find.semantics.byHint('Opens these payments'));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionsPage), findsOneWidget);
      semantics.dispose();
    });

    shellTest('the compare totals open the period spend list', (tester) async {
      await _open(
        tester,
        '/insights/compare',
        overrides: [
          compareProvider.overrideWith((ref, query) async => _compare()),
        ],
      );
      await _tapChart(tester, .5, .5);
      expect(
        _where(tester),
        Routes.transactionsFiltered(
          from: DateTime.utc(2026, 12),
          to: DateTime.utc(2026, 12, 4),
          spentOnly: true,
        ),
      );
    });

    shellTest('a compare category row opens that category for the period', (
      tester,
    ) async {
      await _open(
        tester,
        '/insights/compare',
        overrides: [
          compareProvider.overrideWith((ref, query) async => _compare()),
        ],
      );
      final row = find.text('Food');
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(
        _where(tester),
        Routes.transactionsFiltered(
          from: DateTime.utc(2026, 12),
          to: DateTime.utc(2026, 12, 4),
          category: 'food',
          spentOnly: true,
        ),
      );
    });

    shellTest('a salary week row opens that week of the last cycle', (
      tester,
    ) async {
      await _open(
        tester,
        Routes.insightsHabits,
        overrides: [
          habitsProvider.overrideWith(
            (ref) async => _habits(
              afterSalary: (
                firstWeekPercent: 41,
                weeks: const [Paise(900), Paise(700), Paise(500), Paise(0)],
                // 01:30 IST on 2026-12-01.
                lastCycleStart: DateTime.utc(2026, 11, 30, 20),
              ),
            ),
          ),
          patternsProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        size: _tall,
      );
      final week = find.byKey(const ValueKey('salary-week-2'));
      await tester.ensureVisible(week);
      await tester.tap(week);
      await tester.pumpAndSettle();
      expect(
        _where(tester),
        Routes.transactionsFiltered(
          from: DateTime.utc(2026, 12, 8),
          to: DateTime.utc(2026, 12, 14),
          spentOnly: true,
        ),
      );
    });

    shellTest('a screen reader opens the first salary week', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(
        tester,
        Routes.insightsHabits,
        overrides: [
          habitsProvider.overrideWith(
            (ref) async => _habits(
              afterSalary: (
                firstWeekPercent: 41,
                weeks: const [Paise(900), Paise(700), Paise(500), Paise(0)],
                lastCycleStart: DateTime.utc(2026, 11, 30, 20),
              ),
            ),
          ),
          patternsProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        size: _tall,
      );
      tester.semantics.tap(
        find.semantics.byPredicate((n) => n.label.startsWith('Week 1 ')),
      );
      await tester.pumpAndSettle();
      expect(_where(tester), contains('from=2026-12-01&to=2026-12-07'));
      semantics.dispose();
    });

    shellTest('the save more total opens the payments behind the tips', (
      tester,
    ) async {
      SavingsTip tip(String subject, List<int> ids) => SavingsTip(
        kind: TipKind.foodDelivery,
        subject: subject,
        monthlySaving: const Paise(100000),
        evidenceTxnIds: ids,
        facts: const {'count': 2, 'totalPaise': 1000},
      );
      await _open(
        tester,
        '/insights/save',
        overrides: [
          savingsReportProvider.overrideWith(
            (ref) async => SavingsReport(
              tips: [
                tip('a', [1, 2]),
                tip('b', [2, 3]),
              ],
              totalMonthly: const Paise(200000),
              settled: true,
              savingsRate: 18,
              couldReach: 26,
            ),
          ),
        ],
        size: _tall,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('save-outcome')));
      await tester.pumpAndSettle();
      await _tapChart(tester, .5, .5);
      expect(
        _where(tester),
        Routes.transactionsFiltered(ids: [1, 2, 3], title: 'Save more'),
      );
    });

    shellTest('the compare chart opens the calendar for that day', (
      tester,
    ) async {
      await _open(
        tester,
        '/insights/compare',
        overrides: [
          compareProvider.overrideWith((ref, query) async => _compare()),
        ],
      );
      final chart = tester.getRect(find.byType(DragLineChart));
      await tester.tapAt(chart.center);
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('compare-day'));
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(_where(tester), Routes.calendarOf(2026, 12, day: 2));
    });

    shellTest('a budget card opens its budget, and a payment in it opens', (
      tester,
    ) async {
      await _open(
        tester,
        Routes.budgets,
        overrides: [
          _premium,
          budgetUsageProvider.overrideWith(
            (ref) async => const [
              BudgetUsage(
                category: 'food',
                limit: Paise(1800000),
                spent: Paise(48600),
              ),
            ],
          ),
          ledgerOf([entry(id: 1, paise: 48600, category: 'food')]),
        ],
      );
      await tester.tap(find.text('Food'));
      await tester.pumpAndSettle();
      expect(
        _where(tester),
        Routes.budgetDetail((category: 'food', custom: null)),
      );
      expect(find.text('1 payment'), findsOneWidget);
      await tester.ensureVisible(find.byType(TransactionRow));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TransactionRow));
      await tester.pumpAndSettle();
      expect(_where(tester), Routes.txn(1));
    });

    shellTest('the insights totals open the calendar for this month', (
      tester,
    ) async {
      await _open(tester, Routes.insights);
      await tester.tap(find.byKey(const ValueKey('insights-total')));
      await tester.pumpAndSettle();
      expect(_where(tester), Routes.calendarOf(2026, 12));
    });

    shellTest('the payee strip opens the payments of that month', (
      tester,
    ) async {
      await _open(
        tester,
        '/txn/1',
        overrides: [
          ledgerOf([
            entry(id: 1, at: DateTime.utc(2026, 11, 10, 6)),
            entry(id: 2, at: DateTime.utc(2026, 11, 3, 6)),
          ]),
        ],
      );
      await tester.ensureVisible(find.byType(PayeeMonth));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PayeeMonth));
      await tester.pumpAndSettle();
      final page = tester.widget<TransactionsPage>(
        find.byType(TransactionsPage),
      );
      expect(page.initial.from, DateTime.utc(2026, 11));
      expect(page.initial.to, DateTime.utc(2026, 11, 30));
      expect(find.byKey(const ValueKey('txn-row-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('txn-row-2')), findsOneWidget);
    });
  });

  group('transactions list', () {
    // 2026-12-04 is a Friday; IST is 5:30 ahead of UTC.
    final fri8pm = DateTime.utc(2026, 12, 4, 14, 30);
    final fri1pm = DateTime.utc(2026, 12, 4, 7, 30);
    final sat8pm = DateTime.utc(2026, 12, 5, 14, 30);
    final nextFri8pm = DateTime.utc(2026, 12, 11, 14, 30);
    final oldFri8pm = DateTime.utc(2026, 11, 27, 14, 30);

    Finder row(int id) => find.byKey(ValueKey('txn-row-$id'));
    final chip = find.byKey(const ValueKey('transactions-linked-chip'));

    shellTest('filters by weekday and band', (tester) async {
      await _open(
        tester,
        Routes.transactionsFiltered(
          from: DateTime.utc(2026, 12),
          to: DateTime.utc(2026, 12, 9),
          weekday: 5,
          band: 7,
          spentOnly: true,
        ),
        size: _tall,
        overrides: [
          _premium,
          ledgerOf([
            entry(id: 1, at: fri8pm),
            entry(id: 2, at: fri1pm),
            entry(id: 3, at: sat8pm),
            entry(id: 4, at: nextFri8pm),
            entry(id: 5, at: oldFri8pm),
            entry(id: 6, at: fri8pm, direction: Direction.credit),
          ]),
        ],
      );
      expect(row(1), findsOneWidget);
      for (final id in [2, 3, 4, 5, 6]) {
        expect(row(id), findsNothing, reason: 'row $id');
      }
      expect(find.text('Friday 8-10pm · 1 Dec to 9 Dec'), findsOneWidget);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(chip, findsNothing);
      for (final id in [1, 2, 3, 4, 5]) {
        expect(row(id), findsOneWidget, reason: 'row $id');
      }
    });

    shellTest('filters by date range and category', (tester) async {
      await _open(
        tester,
        Routes.transactionsFiltered(
          from: DateTime.utc(2026, 12),
          to: DateTime.utc(2026, 12, 5),
          category: 'food',
        ),
        size: _tall,
        overrides: [
          _premium,
          ledgerOf([
            entry(id: 1, at: fri8pm, category: 'food'),
            entry(id: 2, at: fri8pm, category: 'shopping'),
            entry(id: 3, at: DateTime.utc(2026, 11, 20), category: 'food'),
            entry(id: 4, at: DateTime.utc(2026, 12, 8), category: 'food'),
          ]),
        ],
      );
      expect(row(1), findsOneWidget);
      for (final id in [2, 3, 4]) {
        expect(row(id), findsNothing, reason: 'row $id');
      }
      expect(find.text('1 Dec to 5 Dec'), findsOneWidget);
    });

    shellTest('a weekday alone names itself', (tester) async {
      await _open(
        tester,
        '${Routes.transactions}?weekday=5',
        size: _tall,
        overrides: [
          _premium,
          ledgerOf([entry(id: 1, at: fri8pm)]),
        ],
      );
      expect(find.text('Friday'), findsOneWidget);
    });

    shellTest('a band alone names itself', (tester) async {
      await _open(
        tester,
        '${Routes.transactions}?band=11',
        size: _tall,
        overrides: [
          _premium,
          ledgerOf([entry(id: 1, at: fri8pm)]),
        ],
      );
      expect(find.text('4-6am'), findsOneWidget);
    });

    test('the query ignores values that do not parse', () {
      final f = TransactionFilter.fromQuery({
        'from': '2026-13',
        'to': 'x',
        'weekday': '9',
        'band': '12',
        'unsure': '1',
      });
      expect(f.hasLinkedPart, isFalse);
      expect(f.unsureOnly, isTrue);
      expect(Routes.transactionsFiltered(), Routes.transactions);
    });
  });

  group('Habits: not categorised line', () {
    const line = ValueKey('uncategorised-line');

    shellTest('covers the heatmap window', (tester) async {
      final asked = <QuestionPeriod>[];
      await _open(
        tester,
        Routes.insightsHabits,
        overrides: [
          ..._habitsOverrides(),
          uncategorisedCountProvider.overrideWith((ref, period) {
            asked.add(period);
            return const AsyncData(2);
          }),
        ],
      );
      expect(find.byKey(line), findsOneWidget);
      expect(asked.last, heatmapRange(DateTime.utc(2026, 12, 9, 6)));
    });

    shellTest('is hidden at 0', (tester) async {
      await _open(
        tester,
        Routes.insightsHabits,
        overrides: [
          ..._habitsOverrides(),
          uncategorisedCountProvider.overrideWith(
            (ref, period) => const AsyncData(0),
          ),
        ],
      );
      expect(find.byKey(line), findsNothing);
    });
  });
}
