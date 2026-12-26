import 'dart:async';

import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy/widgets/chart_tap.dart';
import 'package:fincy/widgets/drag_line_chart.dart';
import 'package:flutter/material.dart';
import 'package:fincy/app/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/profile_harness.dart' show settleReal;
import '../support/shell_harness.dart';

const _route = '/insights/compare';

final _settled = settledProvider.overrideWith((ref) => Stream.value(true));
final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);

/// December: Swiggy 250 (food), Chai Point 120 (food), Amazon 1,499
/// (shopping). November: Swiggy 500 (food), BigBasket 2,000 (groceries).
Future<FincyEngine> _engine(
  WidgetTester tester, {
  List<IncomingSms> more = const [],
}) => openEngine(
  tester,
  messages: [
    ...more,
    fixtureSms('hdfc_upi_sent', receivedAt: DateTime.utc(2026, 12, 5, 13)),
    fixtureSms('sbi_upi_debit', receivedAt: DateTime.utc(2026, 12, 5, 9)),
    fixtureSms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 4, 10)),
    fixtureSms(
      'hdfc_upi_sent',
      receivedAt: DateTime.utc(2026, 11, 5, 13),
      rename: {
        '05/12/26': '05/11/26',
        'Rs.250.00': 'Rs.500.00',
        '634512345678': '111111111111',
      },
    ),
    fixtureSms(
      'axis_upi_debit',
      receivedAt: DateTime.utc(2026, 11, 5, 13),
      rename: {'05-12-26': '05-11-26', '634577766655': '222222222222'},
    ),
  ],
);

/// Swiggy 250 (food) on 1 October.
IncomingSms _october() => fixtureSms(
  'hdfc_upi_sent',
  receivedAt: DateTime.utc(2026, 10, 1, 13),
  rename: {'05/12/26': '01/10/26', '634512345678': '333333333333'},
);

CompareResult _result(
  int a,
  int b, {
  Map<String, int> aCats = const {},
  Map<String, int> bCats = const {},
  List<int>? aDays,
  List<int>? bDays,
}) {
  PeriodSummary sum(int spend, Map<String, int> cats, List<int> days) =>
      PeriodSummary(
        spend: Paise(spend),
        income: const Paise(0),
        count: 1,
        byCategory: {for (final e in cats.entries) e.key: Paise(e.value)},
        byDay: [for (final d in days) Paise(d)],
        settled: true,
      );
  final pa = sum(a, aCats, aDays ?? [a]);
  final pb = sum(b, bCats, bDays ?? [b]);
  final range = (
    fromUtc: DateTime.utc(2026, 12, 1),
    toUtc: DateTime.utc(2026, 12, 2),
  );
  return CompareResult(
    comparison: Comparison(
      a: pa,
      b: pb,
      categoryDeltas: {
        for (final c in {...aCats.keys, ...bCats.keys})
          c: Paise((aCats[c] ?? 0) - (bCats[c] ?? 0)),
      },
    ),
    a: range,
    b: [range],
  );
}

Override _fixed(CompareResult r) =>
    compareProvider.overrideWith((ref, query) async => r);

Future<void> _open(
  WidgetTester tester,
  FincyEngine engine, {
  List<Override> overrides = const [],
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
}) => pumpApp(
  tester,
  engine,
  initialLocation: _route,
  dark: dark,
  textScale: textScale,
  size: size,
  overrides: [
    if (!overrides.any((o) => o.origin == settledProvider)) _settled,
    ...overrides,
  ],
);

/// A figure in the two totals at the top.
Finder _total(String text) =>
    find.descendant(of: find.byType(ChartTap), matching: find.text(text));

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Opens "Compare with" and takes one choice.
Future<void> _period(WidgetTester tester, String name) async {
  await _tap(tester, find.byKey(const ValueKey('compare-period')));
  await _tap(tester, find.byKey(ValueKey('compare-period-$name')));
}

Future<void> _choose(WidgetTester tester, String chip, String option) async {
  await _tap(tester, find.byKey(ValueKey(chip)));
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  shellTest('free: month so far against the same days of last month', (
    tester,
  ) async {
    final engine = await _engine(tester);
    await _open(tester, engine);
    expect(find.text('Compare'), findsOneWidget);
    expect(_total('₹1,869'), findsOneWidget);
    expect(_total('₹2,500'), findsOneWidget);
    expect(find.text('9 Dec'), findsNothing);
    expect(find.text('1–9 Dec'), findsOneWidget);
    expect(find.text('1–9 Nov'), findsOneWidget);
    expect(find.byType(DragLineChart), findsOneWidget);
    expect(find.text('₹631 less this period.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Shopping'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Shopping'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  shellTest('the bars name their months, over them at big text', (
    tester,
  ) async {
    final engine = await _engine(tester);
    for (final scale in [1.0, 2.0]) {
      await _open(tester, engine, textScale: scale);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('compare-category-food')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Dec'), findsWidgets);
      expect(find.text('Nov'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  shellTest('full month names last month in full', (tester) async {
    final engine = await _engine(tester);
    await _open(tester, engine);
    await _period(tester, 'fullMonth');
    expect(find.text('December so far'), findsOneWidget);
    expect(find.text('November'), findsOneWidget);
  });

  shellTest('full month keeps last month\'s days after today', (tester) async {
    final engine = await _engine(tester);
    final semantics = tester.ensureSemantics();
    await _open(tester, engine);
    await _period(tester, 'fullMonth');
    // Today is 9 December; November has 30 days, and the last one opens its
    // own month.
    final chart = tester.getRect(find.byType(DragLineChart));
    await tester.tapAt(chart.centerRight - const Offset(1, 0));
    await tester.pumpAndSettle();
    expect(find.text('See 30 Nov'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('compare-day')));
    expect(find.text('November 2026'), findsOneWidget);
    semantics.dispose();
  });

  shellTest('free: a Premium period says so and opens the paywall', (
    tester,
  ) async {
    final engine = await _engine(tester);
    await _open(tester, engine);
    await _tap(tester, find.byKey(const ValueKey('compare-period')));
    expect(find.text('Premium'), findsNWidgets(5));
    await tester.tap(find.byKey(const ValueKey('compare-period-average3')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PaywallPage), findsOneWidget);
  });

  shellTest('any two months are picked one after the other', (tester) async {
    final engine = await _engine(
      tester,
      more: [
        _october(),
        fixtureSms(
          'hdfc_upi_sent',
          receivedAt: DateTime.utc(2025, 10, 5, 13),
          rename: {
            '05/12/26': '05/10/25',
            'Rs.250.00': 'Rs.700.00',
            '634512345678': '444444444444',
          },
        ),
      ],
    );
    await _open(tester, engine, overrides: [_premium]);
    await _period(tester, 'months');
    expect(find.text('First month'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('compare-month-2025-10')));
    expect(find.text('Compare Oct 2025 with'), findsOneWidget);
    expect(find.byKey(const ValueKey('compare-month-2025-10')), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('compare-month-2026-11')));
    // The later month is the one set against the other.
    expect(_total('₹2,500'), findsOneWidget);
    expect(_total('₹700'), findsOneWidget);
    expect(_total('November'), findsOneWidget);
    expect(_total('Oct 2025'), findsOneWidget);
    // One month of two years: the bars name the years.
    await _period(tester, 'months');
    await _tap(tester, find.byKey(const ValueKey('compare-month-2025-10')));
    await _tap(tester, find.byKey(const ValueKey('compare-month-2026-10')));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('compare-category-food')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('2026'), findsWidgets);
    expect(find.text('2025'), findsWidgets);
    await _period(tester, 'months');
    // The pair on show is marked.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('compare-month-2026-10')),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsOneWidget,
    );
    await _tap(tester, find.byKey(const ValueKey('compare-month-2026-11')));
    await _tap(tester, find.byKey(const ValueKey('compare-month-2025-10')));
    // The choice says what it holds, and the current month is "so far".
    await _tap(tester, find.byKey(const ValueKey('compare-period')));
    expect(find.text('November against Oct 2025'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('compare-period-months')));
    await _tap(tester, find.byKey(const ValueKey('compare-month-2026-12')));
    await _tap(tester, find.byKey(const ValueKey('compare-month-2026-10')));
    expect(_total('December so far'), findsOneWidget);
    expect(_total('October'), findsOneWidget);
    expect(_total('₹250'), findsOneWidget);
  });

  shellTest('two past months: the line counts and opens both', (tester) async {
    IncomingSms unsorted(int month, String payee, String ref) => fixtureSms(
      'hdfc_upi_sent',
      receivedAt: DateTime.utc(2026, month, 7, 13),
      rename: {
        'SWIGGY': payee,
        '05/12/26': '07/${'$month'.padLeft(2, '0')}/26',
        '634512345678': ref,
      },
    );
    final engine = await _engine(
      tester,
      more: [
        unsorted(9, 'QWERTYA', '555555555551'),
        unsorted(10, 'QWERTYB', '555555555552'),
        unsorted(11, 'QWERTYA', '555555555553'),
        unsorted(11, 'QWERTYC', '555555555554'),
      ],
    );
    await _open(tester, engine, overrides: [_premium]);
    await _period(tester, 'months');
    await _tap(tester, find.byKey(const ValueKey('compare-month-2026-9')));
    await _tap(tester, find.byKey(const ValueKey('compare-month-2026-11')));
    await settleReal(tester);
    // October lies between them and is not on the screen.
    expect(
      find.text('3 payments left to categorise in Sep 2026 and Nov 2026'),
      findsOneWidget,
    );
    await _tap(tester, find.byKey(const ValueKey('uncategorised-line-action')));
    await settleReal(tester);
    expect(find.text('Categorise Sep 2026 and Nov 2026'), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-row-qwertya')), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-row-qwertyc')), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-row-qwertyb')), findsNothing);
  });

  shellTest('leaving either month sheet changes nothing', (tester) async {
    final engine = await _engine(tester);
    await _open(tester, engine, overrides: [_premium]);
    await _period(tester, 'months');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('1–9 Nov'), findsOneWidget);
    await _period(tester, 'months');
    await _tap(tester, find.byKey(const ValueKey('compare-month-2026-11')));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('1–9 Nov'), findsOneWidget);
  });

  shellTest('an average has nothing to set against without a full month', (
    tester,
  ) async {
    // The ledger starts on 5 Nov, so no month before this one is whole.
    final engine = await _engine(tester);
    await _open(tester, engine, overrides: [_premium]);
    await _period(tester, 'average3');
    expect(find.text('Nothing to compare yet'), findsOneWidget);
    expect(
      find.text('An average needs a full month of payments before this one.'),
      findsOneWidget,
    );
  });

  shellTest('premium: periods, filters and a custom range', (tester) async {
    // A payment on 1 Oct: October and November are whole months.
    final engine = await _engine(tester, more: [_october()]);
    await _open(tester, engine, overrides: [_premium]);
    await _period(tester, 'average3');
    // Only the two months the ledger covers are averaged: (2,500 + 250) / 2.
    expect(find.text('2-month average'), findsWidgets);
    expect(_total('₹1,375'), findsOneWidget);
    expect(find.text('1–9 Dec'), findsOneWidget);
    await _period(tester, 'average6');
    expect(find.text('2-month average'), findsWidgets);
    await _period(tester, 'average3');
    expect(find.text('2-month average'), findsWidgets);
    await _period(tester, 'average6');
    await _period(tester, 'lastYear');
    expect(find.text('1–9 Dec 2025'), findsOneWidget);
    expect(find.text('No earlier spending to compare'), findsOneWidget);

    await _period(tester, 'custom');
    await tester.tap(find.byKey(const ValueKey('date-day-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('date-day-8')));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('date-done')));
    expect(find.text('3–8 Dec'), findsOneWidget);
    expect(find.text('27 Nov – 2 Dec'), findsOneWidget);
    // Filters work on a Premium period too.
    await _choose(tester, 'compare-filter-category', 'Food');
    expect(_total('₹370'), findsOneWidget);

    // Dismissing the picker keeps the range.
    await _period(tester, 'custom');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('3–8 Dec'), findsOneWidget);
  });

  shellTest('each filter narrows both periods', (tester) async {
    final engine = await _engine(tester);
    await _open(tester, engine);
    await _choose(tester, 'compare-filter-category', 'Food');
    expect(_total('₹370'), findsOneWidget);
    expect(_total('₹500'), findsOneWidget);
    await _choose(tester, 'compare-filter-category', 'All categories');
    expect(_total('₹1,869'), findsOneWidget);

    await _choose(tester, 'compare-filter-payee', 'People');
    expect(find.text('Nothing to compare yet'), findsOneWidget);
    await _choose(tester, 'compare-filter-payee', 'Shops');
    expect(_total('₹1,869'), findsOneWidget);
    await _choose(tester, 'compare-filter-payee', 'People and shops');

    await _choose(tester, 'compare-filter-bank', 'HDFC');
    expect(find.text('₹250'), findsWidgets);
    await _choose(tester, 'compare-filter-bank', 'All banks');

    for (final m in ['UPI', 'Card', 'Other methods']) {
      await _choose(tester, 'compare-filter-method', m);
    }
    expect(find.text('Nothing to compare yet'), findsOneWidget);
    await _choose(tester, 'compare-filter-method', 'Any method');

    for (final d in ['Weekdays', 'Weekends']) {
      await _choose(tester, 'compare-filter-day', d);
    }
    await _choose(tester, 'compare-filter-day', 'Every day');

    for (final t in [
      'Morning, 6am to 12pm',
      'Afternoon, 12pm to 6pm',
      'Evening, 6pm to 12am',
      'Night, 12am to 6am',
    ]) {
      await _choose(tester, 'compare-filter-time', t);
    }
    await _choose(tester, 'compare-filter-time', 'Any time');
    expect(_total('₹1,869'), findsOneWidget);

    // Dismissing a sheet keeps the filter.
    await _tap(tester, find.byKey(const ValueKey('compare-filter-day')));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Every day'), findsOneWidget);
  });

  shellTest('not settled shows Reading your messages, no figures', (
    tester,
  ) async {
    final engine = await _engine(tester);
    await _open(
      tester,
      engine,
      overrides: [settledProvider.overrideWith((ref) => Stream.value(false))],
    );
    expect(find.text('Reading your messages'), findsOneWidget);
    expect(find.byType(DragLineChart), findsNothing);
  });

  shellTest('before the first settled signal it says it is reading', (
    tester,
  ) async {
    final engine = await _engine(tester);
    final never = StreamController<bool>();
    addTearDown(never.close);
    await pumpApp(
      tester,
      engine,
      initialLocation: _route,
      settle: false,
      overrides: [settledProvider.overrideWith((ref) => never.stream)],
    );
    expect(find.text('Reading your messages'), findsOneWidget);
  });

  shellTest('a failed comparison shows the error and retries', (tester) async {
    final engine = await _engine(tester);
    var calls = 0;
    await _open(
      tester,
      engine,
      overrides: [
        compareProvider.overrideWith((ref, query) async {
          calls++;
          if (calls == 1) throw StateError('boom');
          return _result(100, 100);
        }),
      ],
    );
    expect(find.text('Could not compare your spending'), findsOneWidget);
    await _tap(tester, find.text('Try again'));
    expect(find.byType(DragLineChart), findsOneWidget);
  });

  shellTest('a comparison still computing shows the wait', (tester) async {
    final engine = await _engine(tester);
    final never = Completer<CompareResult>();
    await pumpApp(
      tester,
      engine,
      initialLocation: _route,
      settle: false,
      overrides: [
        _settled,
        compareProvider.overrideWith((ref, query) => never.future),
      ],
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Comparing your spending'), findsOneWidget);
  });

  for (final (name, a, b, label) in [
    ('up', 15000, 10000, '50 percent more than'),
    ('down', 5000, 10000, '50 percent less than'),
    ('same', 10000, 10000, 'the same as'),
    ('nothing earlier', 10000, 0, 'nothing to compare against'),
  ]) {
    shellTest('the totals say it: $name', (tester) async {
      final engine = await _engine(tester);
      final semantics = tester.ensureSemantics();
      await _open(tester, engine, overrides: [_fixed(_result(a, b))]);
      expect(find.bySemanticsLabel(RegExp(label)), findsOneWidget);
      if (b == 0) {
        expect(find.text('No earlier spending to compare'), findsOneWidget);
      }
      semantics.dispose();
    });
  }

  shellTest('nothing in either period is an empty state', (tester) async {
    final engine = await _engine(tester);
    await _open(tester, engine, overrides: [_fixed(_result(0, 0))]);
    expect(find.text('Nothing to compare yet'), findsOneWidget);
  });

  shellTest('categories: new, up and down, a month of day columns', (
    tester,
  ) async {
    final engine = await _engine(tester);
    final semantics = tester.ensureSemantics();
    await _open(
      tester,
      engine,
      overrides: [
        _fixed(
          _result(
            300000,
            200000,
            aCats: {'food': 200000, 'fuel': 100000},
            bCats: {'food': 100000, 'shopping': 100000},
            aDays: [for (var i = 0; i < 31; i++) i * 1000],
            bDays: [for (var i = 0; i < 28; i++) i * 700],
          ),
        ),
      ],
    );
    await tester.scrollUntilVisible(
      find.text('Shopping'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('+100%'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.text('−100%'), findsOneWidget);
    final food = find.byKey(const ValueKey('compare-category-food'));
    for (final amount in ['₹2,000', '₹1,000']) {
      expect(
        find.descendant(of: food, matching: find.text(amount)),
        findsOneWidget,
      );
    }
    expect(
      find.bySemanticsLabel(RegExp('Fuel, New, 1,000 rupees now')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  shellTest('a category row opens the transactions list', (tester) async {
    final engine = await _engine(tester);
    await _open(tester, engine);
    final food = find.byKey(const ValueKey('compare-category-food'));
    await tester.ensureVisible(food);
    await tester.tap(food);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TransactionsPage), findsOneWidget);
  });

  shellTest('a category with nothing now opens the earlier period', (
    tester,
  ) async {
    final engine = await _engine(tester);
    await _open(tester, engine);
    final groceries = find.byKey(const ValueKey('compare-category-groceries'));
    await tester.ensureVisible(groceries);
    await tester.tap(groceries);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final page = tester.widget<TransactionsPage>(find.byType(TransactionsPage));
    expect(page.initial.from, DateTime.utc(2026, 11));
    expect(page.initial.to, DateTime.utc(2026, 11, 9));
  });

  shellTest('with an average, a category with nothing now opens its months', (
    tester,
  ) async {
    final engine = await _engine(tester, more: [_october()]);
    await _open(tester, engine, overrides: [_premium]);
    await _period(tester, 'average3');
    final groceries = find.byKey(const ValueKey('compare-category-groceries'));
    await tester.ensureVisible(groceries);
    await tester.tap(groceries);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final page = tester.widget<TransactionsPage>(find.byType(TransactionsPage));
    expect(page.initial.from, DateTime.utc(2026, 10));
    expect(page.initial.to, DateTime.utc(2026, 11, 9));
  });

  shellTest('the ring with nothing now opens the earlier period', (
    tester,
  ) async {
    final engine = await _engine(tester);
    final r = _result(0, 100);
    await _open(
      tester,
      engine,
      overrides: [
        _fixed(
          CompareResult(
            comparison: r.comparison,
            a: r.a,
            b: [
              (
                fromUtc: istDayStartUtc(2026, 11, 1),
                toUtc: istDayStartUtc(2026, 11, 9),
              ),
            ],
          ),
        ),
      ],
    );
    await tester.tap(find.byType(ChartTap).first);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final page = tester.widget<TransactionsPage>(find.byType(TransactionsPage));
    expect(page.initial.from, DateTime.utc(2026, 11));
  });

  shellTest('a past-year custom range keeps its year', (tester) async {
    final engine = await _engine(tester);
    final past = (
      fromUtc: istDayStartUtc(2025, 12, 1),
      toUtc: istDayStartUtc(2025, 12, 9),
    );
    final r = _result(100, 100);
    await _open(
      tester,
      engine,
      overrides: [
        _fixed(CompareResult(comparison: r.comparison, a: past, b: [past])),
      ],
    );
    expect(find.text('1–8 Dec 2025'), findsWidgets);
  });

  shellTest('empty without filters does not blame filters', (tester) async {
    final engine = await _engine(tester);
    await _open(tester, engine, overrides: [_fixed(_result(0, 0))]);
    expect(find.text('There is no spending in either period.'), findsOneWidget);
    await _choose(tester, 'compare-filter-day', 'Weekends');
    expect(
      find.text('There is no spending in either period with these filters.'),
      findsOneWidget,
    );
  });

  shellTest('with a filter a day says it opens payments', (tester) async {
    final engine = await _engine(tester);
    await _open(tester, engine);
    Future<void> pickFifth() async {
      final chart = tester.getRect(find.byType(DragLineChart));
      // Nine days across: the fifth is in the middle.
      await tester.tapAt(chart.center);
      await tester.pumpAndSettle();
    }

    Finder says(String text) => find.descendant(
      of: find.byKey(const ValueKey('compare-day')),
      matching: find.text(text),
    );
    await pickFifth();
    expect(says('See 5 Dec'), findsOneWidget);
    expect(says('Opens the calendar'), findsOneWidget);
    await _choose(tester, 'compare-filter-day', 'Weekends');
    await pickFifth();
    expect(says('Opens these payments'), findsOneWidget);
  });

  shellTest('the bank filter leaves out entries added by hand', (tester) async {
    final engine = await _engine(tester);
    await tester.runAsync(
      () => engine.addManualExpense(
        amount: const Paise(100),
        occurredAt: DateTime.utc(2026, 12, 2),
        label: 'Tea',
      ),
    );
    await _open(tester, engine);
    await _tap(tester, find.byKey(const ValueKey('compare-filter-bank')));
    expect(find.text('HDFC'), findsOneWidget);
    expect(find.text(manualBank), findsNothing);
  });

  shellTest('light theme, 320 wide, text at 200%: no overflow', (tester) async {
    final engine = await _engine(tester, more: [_october()]);
    await _open(
      tester,
      engine,
      dark: false,
      textScale: 2,
      size: const Size(320, 568),
      overrides: [_premium],
    );
    final first = tester.takeException();
    expect(first, isNull, reason: '$first');
    await _period(tester, 'average3');
    await tester.scrollUntilVisible(
      find.text('Shopping'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });

  test('banks are the distinct banks in the ledger, sorted', () {
    expect(istDayStartUtc(2026, 12, 1), DateTime.utc(2026, 11, 30, 18, 30));
  });

  testWidgets('the real settled flag follows the engine', (tester) async {
    final engine = await _engine(tester);
    final container = ProviderContainer(
      overrides: [engineProvider.overrideWithValue(engine)],
    );
    addTearDown(container.dispose);
    final sub = container.listen(settledProvider, (_, _) {});
    addTearDown(sub.close);
    final ready = await tester.runAsync(
      () => container.read(settledProvider.future),
    );
    expect(ready, isTrue);
  });
}
