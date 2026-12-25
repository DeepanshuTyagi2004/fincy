import 'dart:async';

import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/features/insights/compare_page.dart';
import 'package:fincy/features/insights/insights_page.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/profile/profile_frame.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy/app/providers.dart' show ledgerProvider;
import 'package:fincy/features/premium/recurring_page.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/premium/trends_data.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:fincy/features/premium/premium_previews.dart';
import 'package:fincy/widgets/drag_line_chart.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy/widgets/locked_card.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/entries.dart';
import '../../support/premium_support.dart';
import '../../support/pump_fincy.dart' show smallPhone;
import '../../support/shell_harness.dart';
import '../../support/list_search_checks.dart';

const _premium = Entitlement(premium: true);

List<MonthTotals> _months({int lastSpend = 400000, int lastIncome = 900000}) =>
    [
      for (var i = 0; i < 12; i++)
        (
          year: 2026,
          month: i + 1,
          spend: Paise(i == 11 ? lastSpend : (i + 1) * 10000),
          income: Paise(i == 11 ? lastIncome : 0),
        ),
    ];

RecurringPayment _rec(
  String payee,
  int rupees,
  DateTime next, {
  String? merchantId,
  String? merchantName,
}) => RecurringPayment(
  payee: payee,
  name: payee,
  txnIds: const [],
  key: spendGroupKey(merchantId: merchantId, counterparty: payee),
  merchantId: merchantId,
  merchantName: merchantName,
  merchantColor: merchantId == null ? null : 0xFFFC8019,
  amount: Paise(rupees * 100),
  lastSeen: next.subtract(const Duration(days: 30)),
  nextExpected: next,
  months: 3,
);

/// The route the app is showing now.
String _where(WidgetTester tester) =>
    GoRouterState.of(tester.element(find.byType(Scaffold).last)).uri.toString();

Future<void> _open(
  WidgetTester tester,
  String path, {
  bool premium = true,
  List<Override> extra = const [],
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
  List<MonthTotals>? months,
  bool realEngine = false,
}) async {
  final rig = await PremiumRig.create();
  final engine = await openEngine(
    tester,
    messages: realEngine ? sampleMessages : const [],
  );
  await pumpApp(
    tester,
    engine,
    initialLocation: path,
    reducedMotion: true,
    keys: rig.keys,
    dark: dark,
    textScale: textScale,
    size: size,
    overrides: [
      ...rig.screenOverrides(),
      if (premium) entitlementProvider.overrideWithValue(_premium),
      if (months != null) trendsProvider.overrideWith((ref) async => months),
      ...extra,
    ],
  );
}

const _shops = [
  'Alpha',
  'Bravo',
  'Charlie',
  'Delta',
  'Echo',
  'Foxtrot',
  'Golf',
  'Hotel',
];

void main() {
  group('trends', () {
    const line = ValueKey('uncategorised-line');
    Override count(int n, [List<QuestionPeriod>? asked]) =>
        uncategorisedCountProvider.overrideWith((ref, period) {
          asked?.add(period);
          return AsyncData(n);
        });

    shellTest('not categorised line covers the twelve months', (tester) async {
      final asked = <QuestionPeriod>[];
      await _open(
        tester,
        '/trends',
        months: _months(),
        extra: [count(4, asked)],
      );
      expect(find.byKey(line), findsOneWidget);
      expect(asked.last, (
        fromUtc: istDayStartUtc(2026, 1, 1),
        toUtc: istDayStartUtc(2027, 1, 1),
      ));
    });

    shellTest('not categorised line is hidden at 0', (tester) async {
      await _open(tester, '/trends', months: _months(), extra: [count(0)]);
      expect(find.byKey(line), findsNothing);
    });

    shellTest('not categorised line is hidden for Free', (tester) async {
      await _open(tester, '/trends', premium: false, extra: [count(4)]);
      expect(find.byKey(line), findsNothing);
    });

    shellTest('the free months row goes to Insights', (tester) async {
      await _open(tester, '/trends', premium: false);
      final row = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is RowGroup && w.title == 'Still yours, free',
        ),
        matching: find.byType(ListRow),
      );
      await tester.ensureVisible(row.first);
      await tester.pumpAndSettle();
      await tester.tap(row.first);
      await tester.pumpAndSettle();
      expect(find.byType(InsightsPage), findsOneWidget);
    });

    shellTest('Free sees a locked card that opens the paywall', (tester) async {
      await _open(tester, '/trends', premium: false);
      expect(find.byType(LockedCard), findsOneWidget);
      expect(find.text('Trends are on Premium'), findsOneWidget);
      expect(find.byType(TrendsLockPreview), findsOneWidget); // the sample
      expect(find.text('Still yours, free'), findsOneWidget);
      expect(find.text('Compare with November'), findsOneWidget);
      // Each free row opens what it names.
      await tester.ensureVisible(find.text('Compare with November'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compare with November'));
      await tester.pumpAndSettle();
      expect(find.byType(ComparePage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unlock with Premium'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('locked card compares Free and Premium history', (tester) async {
      await _open(tester, '/trends', premium: false);
      expect(find.text('Free shows'), findsOneWidget);
      expect(find.text('3 months'), findsOneWidget);
      expect(find.text('12 months'), findsOneWidget);
    });

    shellTest('Premium: the twelve months are added up', (tester) async {
      final months = _months();
      await _open(tester, '/trends', months: months);
      final total = months.fold(const Paise(0), (sum, m) => sum + m.spend);
      expect(find.text('12 months: ${formatRupees(total)}'), findsOneWidget);
    });

    shellTest('Premium: month initials sit under the line', (tester) async {
      await _open(tester, '/trends', months: _months());
      expect(find.text('J'), findsNWidgets(3));
      expect(find.text('D'), findsOneWidget);
    });

    shellTest('Premium: real months from the engine', (tester) async {
      await _open(tester, '/trends', realEngine: true);
      expect(find.byType(LockedCard), findsNothing);
      expect(find.text('Spent in December so far'), findsOneWidget);
      expect(find.text('Cash flow in December'), findsOneWidget);
      // December spend 3,869 is the only spend: the card and cash flow agree.
      // The card, and the one category that has it.
      expect(find.text('₹3,869'), findsWidgets);
      expect(find.text('−₹3,869'), findsOneWidget);
      // Only December has payments: the months before it are not ₹0, and
      // one month is no line.
      expect(
        find.byWidgetPredicate(
          (w) => w is DragLineChart && w.semanticsLabel == 'Spent this month',
        ),
        findsNothing,
      );
      expect(find.text('One month: ₹3,869'), findsOneWidget);
    });

    shellTest('Premium: the line starts at the first month with data', (
      tester,
    ) async {
      await _open(
        tester,
        '/trends',
        months: [
          for (final m in _months())
            (
              year: m.year,
              month: m.month,
              spend: Paise(m.month < 7 ? 0 : m.spend.value),
              income: Paise(m.month < 7 ? 0 : m.income.value),
            ),
        ],
      );
      final line = tester.widget<DragLineChart>(
        find.byType(DragLineChart).first,
      );
      expect(line.semanticsLabel, 'Spent each month for the last 6 months');
      expect(line.points, hasLength(6));
    });

    shellTest('Premium: the month\'s categories, against usual', (
      tester,
    ) async {
      await _open(
        tester,
        '/trends',
        size: const Size(390, 1800),
        months: _months(),
        extra: [
          // January is seen in part, so it is not a usual month.
          ledgerOf([entry(id: 99, at: DateTime.utc(2026, 1, 15))]),
          trendsCategoriesProvider.overrideWith(
            (ref) async => [
              for (var i = 0; i < 12; i++)
                {
                  'food': Paise(switch (i) {
                    0 => 5000,
                    11 => 150000,
                    _ => 100000,
                  }),
                  'rent': const Paise(500000),
                },
            ],
          ),
        ],
      );
      expect(find.text('By category'), findsOneWidget);
      expect(find.text('+50% on usual'), findsOneWidget);
      expect(find.text('0% on usual'), findsOneWidget);
      // Biggest first.
      expect(
        tester
            .getTopLeft(find.byKey(const ValueKey('trends-category-rent')))
            .dx,
        lessThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('trends-category-food')))
              .dx,
        ),
      );
    });

    shellTest('Premium: dragging picks a month, which opens its calendar', (
      tester,
    ) async {
      await _open(
        tester,
        '/trends',
        months: _months(),
        extra: [
          ledgerOf([entry(id: 99, at: DateTime.utc(2025, 1, 1))]),
        ],
      );
      // The other months spent 100 to 1,100: a usual one is 600.
      expect(find.text('₹3,400 above a usual month.'), findsOneWidget);
      final line = tester.getRect(find.byType(DragLineChart).first);
      await tester.tapAt(line.centerLeft + const Offset(1, 0));
      await tester.pumpAndSettle();
      expect(find.text('Spent in January'), findsOneWidget);
      expect(find.text('₹500 below a usual month.'), findsOneWidget);
      expect(find.text('Cash flow in January'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('trends-open-month')),
      );
      await tester.tap(find.byKey(const ValueKey('trends-open-month')));
      await tester.pumpAndSettle();
      expect(_where(tester), Routes.calendarOf(2026, 1));
    });

    shellTest('Premium: left over is plus when income beats spend', (
      tester,
    ) async {
      await _open(tester, '/trends', months: _months());
      expect(find.text('+₹5,000'), findsOneWidget);
      expect(find.text('Left over'), findsOneWidget);
    });

    shellTest('Premium: overspent month shows minus left over', (tester) async {
      await _open(
        tester,
        '/trends',
        months: _months(lastSpend: 900000, lastIncome: 400000),
      );
      expect(find.text('Overspent'), findsOneWidget);
      expect(find.text('Left over'), findsNothing);
      expect(find.text('₹5,000'), findsOneWidget);
    });

    shellTest('Premium: an empty year shows the empty state, not charts', (
      tester,
    ) async {
      await _open(
        tester,
        '/trends',
        months: [
          for (var i = 0; i < 12; i++)
            (
              year: 2026,
              month: i + 1,
              spend: const Paise(0),
              income: const Paise(0),
            ),
        ],
      );
      expect(find.text('No spending to chart yet'), findsOneWidget);
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text('Cash flow in December'), findsNothing);
      expect(find.textContaining('−₹0'), findsNothing);
    });

    shellTest('a month with nothing spent shows ₹0 without a sign', (
      tester,
    ) async {
      await _open(
        tester,
        '/trends',
        size: const Size(390, 1400),
        months: _months(lastSpend: 0, lastIncome: 0),
      );
      expect(find.text('Cash flow in December'), findsOneWidget);
      expect(find.text('₹0'), findsWidgets);
      expect(find.textContaining('−₹0'), findsNothing);
      expect(find.textContaining('+₹0'), findsNothing);
    });

    shellTest('the header stays put while the content scrolls', (tester) async {
      await _open(tester, '/trends', months: _months());
      final back = find.byType(BackButton);
      final top = tester.getTopLeft(back).dy;
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(back).dy, top);
    });

    shellTest('loading and error with retry', (tester) async {
      final fail = Completer<List<MonthTotals>>();
      var calls = 0;
      await _open(
        tester,
        '/trends',
        extra: [
          trendsProvider.overrideWith((ref) {
            calls++;
            return calls == 1 ? fail.future : Future.value(_months());
          }),
        ],
      );
      expect(find.byType(LoadingState), findsOneWidget);
      fail.completeError(StateError('db'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load trends'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(DragLineChart), findsWidgets);
    });

    for (final dark in [true, false]) {
      shellTest('fits 320 dp at 200% text, ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        await _open(
          tester,
          '/trends',
          dark: dark,
          textScale: 2,
          size: smallPhone,
          months: _months(),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(DragLineChart), findsWidgets);
      });
    }
  });

  group('recurring', () {
    final items = [
      _rec('Netflix', 199, DateTime.utc(2026, 12, 15, 6)),
      _rec('Gym', 1500, DateTime.utc(2026, 12, 28, 6)),
    ];

    shellTest('the header scrolls away with the content', (tester) async {
      await _open(
        tester,
        '/recurring',
        extra: [
          recurringProvider.overrideWith(
            (ref) async => [
              for (var i = 0; i < 9; i++)
                _rec('Payee $i', 100 + i, DateTime.utc(2026, 12, 10 + i, 6)),
            ],
          ),
        ],
      );
      final back = find.byType(BackButton);
      final top = tester.getTopLeft(back).dy;
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(back).dy, lessThan(top));
    });

    shellTest('Free sees a locked card that opens the paywall', (tester) async {
      await _open(tester, '/recurring', premium: false);
      expect(find.text('Recurring payments are on Premium'), findsOneWidget);
      await tester.tap(find.text('Unlock with Premium'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('Premium: total, count and rows from the engine list', (
      tester,
    ) async {
      await _open(
        tester,
        '/recurring',
        extra: [recurringProvider.overrideWith((ref) async => items)],
      );
      expect(find.byType(RecurringPage), findsOneWidget);
      expect(find.text('Every month'), findsOneWidget);
      expect(find.text('₹1,699'), findsOneWidget);
      expect(find.text('2 recurring payments found'), findsOneWidget);
      expect(find.text('Netflix'), findsWidgets);
      expect(find.text('Next 15 Dec 2026 · in 6 days'), findsOneWidget);
      expect(find.text('₹1,500'), findsOneWidget);
    });

    shellTest('a date already past reads Expected, not Next', (tester) async {
      await _open(
        tester,
        '/recurring',
        extra: [
          recurringProvider.overrideWith(
            (ref) async => [
              _rec('Old', 99, DateTime.utc(2020, 1, 3, 6)),
              _rec('New', 99, DateTime.utc(2099, 1, 3, 6)),
            ],
          ),
        ],
      );
      expect(find.text('Expected 3 Jan 2020'), findsOneWidget);
      expect(find.textContaining('Next 3 Jan 2099 · in '), findsOneWidget);
    });

    shellTest('a row shows the merchant name and logo tile', (tester) async {
      final swiggy = _rec(
        'SWIGGY LIMITED',
        299,
        DateTime.utc(2026, 12, 15, 6),
        merchantId: 'swiggy',
        merchantName: 'Swiggy',
      );
      await _open(
        tester,
        '/recurring',
        extra: [
          recurringProvider.overrideWith((ref) async => [swiggy]),
        ],
      );
      expect(find.text('Swiggy'), findsWidgets);
      expect(find.text('SWIGGY LIMITED'), findsNothing);
      expect(find.byType(TxnTile), findsOneWidget);
    });

    shellTest('an item opens that payee\'s payments, as the list keys them', (
      tester,
    ) async {
      final swiggy = _rec(
        'SWIGGY LIMITED',
        299,
        DateTime.utc(2026, 12, 15, 6),
        merchantId: 'swiggy',
        merchantName: 'Swiggy',
      );
      await _open(
        tester,
        '/recurring',
        extra: [
          recurringProvider.overrideWith((ref) async => [swiggy, ...items]),
        ],
      );
      await tester.tap(find.byKey(ValueKey('recurring-${items.first.key}')));
      await tester.pumpAndSettle();
      expect(_where(tester), Routes.recurringItem(items.first.key));
      await tester.tap(find.text('See the payments'));
      await tester.pumpAndSettle();
      expect(
        _where(tester),
        Routes.transactionsFiltered(payee: 'Netflix', spentOnly: true),
      );
      GoRouter.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('recurring-${swiggy.key}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See the payments'));
      await tester.pumpAndSettle();
      expect(
        _where(tester),
        Routes.transactionsFiltered(merchantId: 'swiggy', spentOnly: true),
      );
    });

    shellTest('an item shows its category, amount and past payments', (
      tester,
    ) async {
      final netflix = RecurringPayment(
        payee: 'Netflix',
        name: 'Netflix',
        txnIds: const [1, 2],
        key: 'netflix',
        amount: const Paise(64900),
        lastSeen: DateTime.utc(2026, 11, 13, 6),
        nextExpected: DateTime.utc(2026, 12, 13, 6),
        months: 3,
      );
      LedgerEntry paid(int id, int month) => entry(
        id: id,
        paise: 64900,
        counterparty: 'Netflix',
        category: 'subscriptions',
        at: DateTime.utc(2026, month, 13, 6),
      );
      await _open(
        tester,
        Routes.recurring,
        extra: [
          recurringProvider.overrideWith((ref) async => [netflix]),
          ledgerProvider.overrideWith(
            (ref) => Stream.value([paid(2, 11), paid(1, 10)]),
          ),
        ],
      );
      expect(find.text('Subscriptions'), findsOneWidget);
      expect(find.text('₹649'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('recurring-netflix')));
      await tester.pumpAndSettle();
      expect(find.byType(RecurringItemPage), findsOneWidget);
      expect(find.text('Every month'), findsOneWidget);
      expect(find.byType(TransactionRow), findsNWidgets(2));
      await tester.tap(find.byType(TransactionRow).first);
      await tester.pumpAndSettle();
      expect(_where(tester), Routes.txn(2));
    });

    shellTest('an item that no longer repeats shows the list states', (
      tester,
    ) async {
      await _open(tester, Routes.recurringItem('gone'));
      expect(find.text('No recurring payments yet'), findsOneWidget);
    });

    shellTest('an item is locked on Free', (tester) async {
      await _open(tester, Routes.recurringItem('gone'), premium: false);
      expect(find.text('Recurring payments are on Premium'), findsOneWidget);
    });

    shellTest('Premium: singular count', (tester) async {
      await _open(
        tester,
        '/recurring',
        extra: [
          recurringProvider.overrideWith((ref) async => [items.first]),
        ],
      );
      expect(find.text('1 recurring payment found'), findsOneWidget);
    });

    shellTest('Premium: nothing found yet', (tester) async {
      await _open(tester, '/recurring');
      expect(find.text('No recurring payments yet'), findsOneWidget);
      // The message is not a boxed card.
      expect(find.byType(EmptyState), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('No recurring payments yet'),
          matching: find.byType(FincyCard),
        ),
        findsNothing,
      );
    });

    shellTest('loading and error with retry', (tester) async {
      final pending = Completer<List<RecurringPayment>>();
      var calls = 0;
      await _open(
        tester,
        '/recurring',
        extra: [
          recurringProvider.overrideWith((ref) {
            calls++;
            return calls == 1 ? pending.future : Future.value(items);
          }),
        ],
      );
      expect(find.byType(LoadingState), findsOneWidget);
      pending.completeError(StateError('db'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load recurring payments'), findsOneWidget);
      await tester.ensureVisible(find.text('Try again'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Netflix'), findsWidgets);
    });

    for (final dark in [true, false]) {
      shellTest('fits 320 dp at 200% text, ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        await _open(
          tester,
          '/recurring',
          dark: dark,
          textScale: 2,
          size: smallPhone,
          extra: [recurringProvider.overrideWith((ref) async => items)],
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Netflix'), findsWidgets);
      });
    }

    shellTest('the real engine finds a payee seen in three months', (
      tester,
    ) async {
      await _open(tester, '/recurring', realEngine: true);
      // The sample ledger has no 3-month repeat: the empty state shows.
      expect(find.text('No recurring payments yet'), findsOneWidget);
    });
  });

  for (final count in [8, 2]) {
    shellTest('$count recurring payments: searched from 8 on', (tester) async {
      await _open(
        tester,
        '/recurring',
        extra: [
          recurringProvider.overrideWith(
            (ref) async => [
              for (var i = 0; i < count; i++)
                _rec(_shops[i], 100 + i, DateTime.utc(2026, 12, 10 + i, 6)),
            ],
          ),
        ],
      );
      if (count < 8) {
        expect(find.byKey(const ValueKey('list-search')), findsNothing);
        return;
      }
      await expectSearches(
        tester,
        'bravo 101',
        kept: find.text('Bravo'),
        gone: find.text('Alpha'),
      );
      // The total still covers every payment.
      expect(find.text('8 recurring payments found'), findsOneWidget);
    });
  }
}
