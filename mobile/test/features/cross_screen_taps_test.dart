import 'package:drift/drift.dart' show Value;
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/insights/breakdown.dart';
import 'package:fincy/features/insights/compare_periods.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/profile/ledger_insights.dart';
import 'package:fincy/features/transactions/insight_query.dart';
import 'package:fincy/features/transactions/transaction_filter.dart';
import 'package:fincy/widgets/chart_tap.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;
import 'package:fincy/widgets/drag_line_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/entries.dart';
import '../support/shell_harness.dart';

final _settled = settledProvider.overrideWith((ref) => Stream.value(true));
final _now = DateTime.utc(2026, 12, 9, 6);

/// The route the app is showing now.
Uri _where(WidgetTester tester) => Uri.parse(
  GoRouterState.of(tester.element(find.byType(Scaffold).last)).uri.toString(),
);

Future<void> _open(
  WidgetTester tester,
  String path, {
  List<Override> overrides = const [],
  Size size = const Size(390, 2000),
}) async {
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    initialLocation: path,
    reducedMotion: true,
    size: size,
    overrides: [_settled, ...overrides],
  );
}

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

Future<void> _shops(WidgetTester tester) async {
  final chip = find.byKey(const ValueKey('compare-filter-payee'));
  await tester.ensureVisible(chip);
  await tester.tap(chip);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Shops').last);
  await tester.pumpAndSettle();
}

/// Entries of December 2026 over eight categories, so "Other" has members.
List<LedgerEntry> _december() => [
  for (final (i, c) in [
    'food',
    'rent',
    'shopping',
    'travel',
    'groceries',
    'health',
    'fuel',
    'bills',
  ].indexed)
    entry(
      id: i + 1,
      paise: (900 - i * 100) * 100,
      category: c,
      at: DateTime.utc(2026, 12, 2 + i, 6),
    ),
  entry(id: 20, paise: 5000, at: DateTime.utc(2026, 12, 3, 6)),
  entry(
    id: 21,
    paise: 7700,
    at: DateTime.utc(2026, 11, 20, 6),
    category: 'fuel',
  ),
  entry(id: 22, paise: 999900, direction: Direction.credit, category: 'food'),
];

Future<void> _tapShown(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  group('Compare taps carry the active filters', () {
    final compare = compareProvider.overrideWith((ref, q) async => _compare());

    shellTest('the ring opens the filtered list', (tester) async {
      await _open(tester, '/insights/compare', overrides: [compare]);
      await _shops(tester);
      await tester.tap(find.byType(ChartTap).first);
      await tester.pumpAndSettle();
      final q = _where(tester).queryParameters;
      expect(q['pk'], 'shop');
      expect(q['dir'], 'spent');
      expect(q['from'], '2026-12-01');
    });

    shellTest('a category row opens its filtered list', (tester) async {
      await _open(tester, '/insights/compare', overrides: [compare]);
      await _shops(tester);
      final food = find.byKey(const ValueKey('compare-category-food'));
      await tester.ensureVisible(food);
      await tester.tap(food);
      await tester.pumpAndSettle();
      final q = _where(tester).queryParameters;
      expect(q['pk'], 'shop');
      expect(q['category'], 'food');
    });

    shellTest('a day opens that day filtered, the calendar when none', (
      tester,
    ) async {
      await _open(tester, '/insights/compare', overrides: [compare]);
      await _shops(tester);
      final chart = tester.getRect(find.byType(DragLineChart));
      await tester.tapAt(chart.center);
      await tester.pumpAndSettle();
      await _tapShown(tester, find.byKey(const ValueKey('compare-day')));
      final q = _where(tester).queryParameters;
      expect(q['pk'], 'shop');
      expect(q['from'], '2026-12-02');
      expect(q['to'], '2026-12-02');
    });

    shellTest('with no filter the figures still open as before', (
      tester,
    ) async {
      await _open(tester, '/insights/compare', overrides: [compare]);
      await tester.tap(find.byType(ChartTap).first);
      await tester.pumpAndSettle();
      expect(_where(tester).queryParameters.containsKey('pk'), isFalse);
    });

    shellTest('the list sums to the figure under every filter', (tester) async {
      final engine = await openEngine(
        tester,
        messages: [
          fixtureSms(
            'hdfc_upi_sent',
            receivedAt: DateTime.utc(2026, 12, 5, 13),
          ),
          fixtureSms('sbi_upi_debit', receivedAt: DateTime.utc(2026, 12, 5, 9)),
          fixtureSms(
            'icici_upi_debit',
            receivedAt: DateTime.utc(2026, 12, 4, 22),
          ),
        ],
      );
      final entries = await engine.watchLedger().first;
      final range = monthSoFarRange(_now);
      const filters = [
        InsightFilters(payeeKind: PayeeKind.shop),
        InsightFilters(payeeKind: PayeeKind.person),
        InsightFilters(bank: 'HDFC'),
        InsightFilters(method: PaymentMethod.upi),
        InsightFilters(method: PaymentMethod.card),
        InsightFilters(dayKind: DayKind.weekend),
        InsightFilters(dayKind: DayKind.weekday),
        InsightFilters(dayPart: DayPart.night),
        InsightFilters(dayPart: DayPart.morning),
        InsightFilters(dayPart: DayPart.afternoon),
        InsightFilters(dayPart: DayPart.evening),
        InsightFilters(categories: {'food'}),
        InsightFilters(
          categories: {'food', 'shopping'},
          payeeKind: PayeeKind.shop,
          dayKind: DayKind.weekday,
        ),
      ];
      for (final f in filters) {
        final summary = await engine.periodSummary(
          range.fromUtc,
          range.toUtc,
          filters: f,
        );
        final uri = Uri.parse(periodListRoute(range, insight: f));
        final listed = filterEntries(
          entries,
          TransactionFilter.fromQuery(uri.queryParameters),
          _now,
        );
        expect(
          listed.fold(0, (s, e) => s + e.amount.value),
          summary.spend.value,
          reason: '${uri.queryParameters}',
        );
      }
    });
  });

  group('the filter query', () {
    test('round trips, and a link without filters has none', () {
      const f = InsightFilters(
        categories: {'food', 'other'},
        payeeKind: PayeeKind.person,
        bank: 'HDFC',
        method: PaymentMethod.card,
        dayKind: DayKind.weekend,
        dayPart: DayPart.night,
      );
      final back = insightFromQuery(insightQuery(f))!;
      expect(back.categories, {'food', 'other'});
      expect(back.payeeKind, PayeeKind.person);
      expect(back.bank, 'HDFC');
      expect(back.method, PaymentMethod.card);
      expect(back.dayKind, DayKind.weekend);
      expect(back.dayPart, DayPart.night);
      expect(insightFromQuery(const {}), isNull);
      expect(insightFromQuery(const {'pk': 'robot', 'cats': ','}), isNull);
      expect(const TransactionFilter().withoutLinkedPart().insight, isNull);
      expect(TransactionFilter(insight: f).withoutLinkedPart().insight, isNull);
    });
  });

  group('the spending rows open what they sum', () {
    test('every slice, Other included, lists exactly its amount', () {
      final entries = _december();
      final slices = breakdown(
        entries,
        year: 2026,
        month: 12,
        spent: true,
        nowUtc: _now,
      );
      final other = slices.last;
      expect(other.isOther, isTrue);
      expect(other.categories, containsAll(['other', 'bills', 'fuel']));
      expect(slices.first.categories, {slices.first.key});
      final range = (
        fromUtc: istMonthStartUtc(_now),
        toUtc: istMonthStartUtc(_now, monthsBack: -1),
      );
      for (final s in slices) {
        final uri = Uri.parse(
          periodListRoute(
            range,
            insight: InsightFilters(categories: s.categories),
          ),
        );
        final listed = filterEntries(
          entries,
          TransactionFilter.fromQuery(uri.queryParameters),
          _now,
        );
        expect(
          listed.fold(0, (sum, e) => sum + e.amount.value),
          s.amount.value,
          reason: s.key,
        );
      }
      expect(
        breakdown(
          entries,
          year: 2026,
          month: 12,
          spent: false,
          nowUtc: _now,
        ).single.categories,
        isEmpty,
      );
    });

    shellTest('See payments on the Other slice opens its categories', (
      tester,
    ) async {
      await _open(tester, '/insights', overrides: [ledgerOf(_december())]);
      final other = find.byKey(const ValueKey('slice-row-other'));
      await tester.ensureVisible(other);
      await tester.tap(other);
      await tester.pumpAndSettle();
      final see = find.byKey(const ValueKey('slice-see-payments'));
      await tester.scrollUntilVisible(
        see,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(see);
      await tester.pumpAndSettle();
      final q = _where(tester).queryParameters;
      expect(q['dir'], 'spent');
      expect(q['from'], '2026-12-01');
      expect(q['to'], '2026-12-31');
      expect(q['cats']!.split(','), containsAll(['other', 'bills', 'fuel']));
    });

    shellTest('a Received source opens the money from its payers', (
      tester,
    ) async {
      await _open(tester, '/insights', overrides: [ledgerOf(_december())]);
      await tester.tap(find.text('Received').first);
      await tester.pumpAndSettle();
      final see = find.byKey(const ValueKey('source-Swiggy'));
      await tester.ensureVisible(see);
      await tester.tap(see);
      await tester.pumpAndSettle();
      final q = _where(tester).queryParameters;
      expect(q['dir'], 'received');
      expect(q['from'], '2026-12-01');
      expect(q['to'], '2026-12-31');
      expect(payersFromQuery(q), {'Swiggy'});
    });
  });

  group('the received rows open what they sum', () {
    test(
      'every slice, Other and no-payer income included, lists its amount',
      () {
        final entries = [
          for (var i = 0; i < 8; i++)
            entry(
              id: i + 1,
              paise: (900 - i * 100) * 100,
              direction: Direction.credit,
              counterparty: 'Payer $i',
              at: DateTime.utc(2026, 12, 2 + i, 6),
            ),
          entry(
            id: 20,
            paise: 5000,
            direction: Direction.credit,
            counterparty: null,
            at: DateTime.utc(2026, 12, 3, 6),
          ),
          // Last month, spend and a UPI-id-only payer stay out of the slices.
          entry(
            id: 21,
            paise: 7700,
            direction: Direction.credit,
            counterparty: 'Payer 0',
            at: DateTime.utc(2026, 11, 20, 6),
          ),
          entry(id: 22, paise: 1234, at: DateTime.utc(2026, 12, 3, 6)),
        ];
        final slices = breakdown(
          entries,
          year: 2026,
          month: 12,
          spent: false,
          nowUtc: _now,
        );
        expect(slices.last.isOther, isTrue);
        expect(slices.last.payers, contains(''));
        expect(slices.first.payers, {slices.first.key});
        final range = (
          fromUtc: istMonthStartUtc(_now),
          toUtc: istMonthStartUtc(_now, monthsBack: -1),
        );
        for (final s in slices) {
          final uri = Uri.parse(periodListRoute(range, payers: s.payers));
          final listed = filterEntries(
            entries,
            TransactionFilter.fromQuery(uri.queryParameters),
            _now,
          );
          expect(
            listed.fold(0, (sum, e) => sum + e.amount.value),
            s.amount.value,
            reason: s.key,
          );
        }
      },
    );

    test('the payers survive the link, and a broken value is dropped', () {
      expect(payersFromQuery(payersQuery({'b', '', 'a'})), {'a', 'b', ''});
      expect(payersFromQuery(const {}), isNull);
      expect(payersFromQuery(const {'payers': 'nope'}), isNull);
      expect(payersFromQuery(const {'payers': '[1]'}), isNull);
      expect(payersFromQuery(const {'payers': '{}'}), isNull);
      expect(const TransactionFilter(payers: {'a'}).hasLinkedPart, isTrue);
      expect(
        const TransactionFilter(payers: {'a'}).withoutLinkedPart().payers,
        isNull,
      );
    });
  });

  shellTest('Profile and Save more show the same savings rate', (tester) async {
    final engine = await openEngine(tester);
    Future<void> add(int paise, String direction, DateTime at) => engine
        .database
        .into(engine.database.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: paise,
            direction: direction,
            ledgerClass: direction == 'debit' ? 'spend' : 'income',
            occurredAt: at,
            bank: 'HDFC',
            method: 'upi',
            counterparty: const Value('Someone'),
          ),
        );
    await tester.runAsync(() async {
      // November: 3,000 in, 1,000.01 out keeps 66.66 percent.
      await add(300000, 'credit', DateTime.utc(2026, 11, 5, 6));
      await add(100001, 'debit', DateTime.utc(2026, 11, 8, 6));
      // December and October must not count.
      await add(900000, 'debit', DateTime.utc(2026, 12, 2, 6));
      await add(900000, 'credit', DateTime.utc(2026, 10, 2, 6));
      await engine.reclassify();
    });
    final report = await tester.runAsync(() => engine.savingsTips(_now));
    final entries = await tester.runAsync(() => engine.watchLedger().first);
    expect(report!.savingsRate, 67);
    expect(savingsPercent(entries!, _now), report.savingsRate);
  });

  group('Save more evidence follows what the user can open', () {
    SavingsTip tip(String subject, List<int> ids) => SavingsTip(
      kind: TipKind.foodDelivery,
      subject: subject,
      monthlySaving: const Paise(100000),
      evidenceTxnIds: ids,
      facts: const {'count': 2, 'totalPaise': 1000},
    );
    final report = savingsReportProvider.overrideWith(
      (ref) async => SavingsReport(
        tips: [
          tip('a', [1]),
          tip('b', [2]),
          tip('c', [3]),
          tip('locked', [4, 5]),
        ],
        totalMonthly: const Paise(400000),
        settled: true,
        savingsRate: 18,
        couldReach: 26,
      ),
    );

    shellTest('Free: the gauge lists the three open tips only', (tester) async {
      await _open(
        tester,
        '/insights/save',
        size: const Size(390, 3000),
        overrides: [report],
      );
      await tester.tap(find.byType(ChartTap));
      await tester.pumpAndSettle();
      expect(
        _where(tester).toString(),
        Routes.transactionsFiltered(ids: [1, 2, 3], title: 'Save more'),
      );
    });

    shellTest('Premium: the gauge lists every tip', (tester) async {
      await _open(
        tester,
        '/insights/save',
        overrides: [
          report,
          entitlementProvider.overrideWithValue(
            const Entitlement(premium: true),
          ),
        ],
      );
      await tester.tap(find.byType(ChartTap));
      await tester.pumpAndSettle();
      expect(
        _where(tester).toString(),
        Routes.transactionsFiltered(ids: [1, 2, 3, 4, 5], title: 'Save more'),
      );
    });
  });
}
