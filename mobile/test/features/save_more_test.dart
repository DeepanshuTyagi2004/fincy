import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:fincy/app/format.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/widgets/locked_card.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;
import 'package:fincy/features/insights/save_tip_card.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/shell_harness.dart';

const _premium = Entitlement(premium: true);

SavingsTip _tip(
  TipKind kind,
  String subject,
  int rupees,
  Map<String, int> facts, {
  List<int> ids = const [1, 2],
}) => SavingsTip(
  kind: kind,
  subject: subject,
  monthlySaving: Paise(rupees * 100),
  evidenceTxnIds: ids,
  facts: facts,
);

final _food = _tip(TipKind.foodDelivery, 'delivery', 1600, const {
  'count': 16,
  'totalPaise': 640000,
});
final _small = _tip(TipKind.smallPayments, 'under100', 900, const {
  'count': 74,
  'totalPaise': 305000,
});
final _subscription = _tip(TipKind.subscription, 'netflix', 499, const {
  'amountPaise': 49900,
  'months': 4,
});
final _weekend = _tip(TipKind.weekendSpend, 'weekend', 700, const {
  'weekendPaise': 900000,
  'weekdayPaise': 1200000,
});
final _category = _tip(TipKind.categoryAboveAverage, 'shopping', 650, const {
  'totalPaise': 1500000,
  'averagePaise': 1000000,
  'count': 5,
});
final _salary = _tip(TipKind.afterSalaryWeek, 'salaryWeek', 480, const {
  'cycles': 3,
  'firstWeekPaise': 800000,
  'laterWeekPaise': 400000,
});
final _cabs = _tip(TipKind.cabsVsMetro, 'transport', 420, const {
  'cabCount': 6,
  'cabFarePaise': 25000,
  'metroCount': 3,
  'metroFarePaise': 6000,
});
final _late = _tip(TipKind.lateNight, 'delivery', 300, const {
  'count': 5,
  'totalPaise': 200000,
});

SavingsReport _report(
  List<SavingsTip> tips, {
  bool settled = true,
  int? rate = 18,
  int? reach = 26,
  int dismissed = 0,
}) => SavingsReport(
  dismissedThisMonth: dismissed,
  tips: tips,
  totalMonthly: Paise(tips.fold(0, (s, t) => s + t.monthlySaving.value)),
  settled: settled,
  savingsRate: rate,
  couldReach: reach,
);

Override _reportOf(SavingsReport report) =>
    savingsReportProvider.overrideWith((ref) async => report);

Future<void> _open(
  WidgetTester tester, {
  required List<Override> overrides,
  bool premium = false,
  double textScale = 1,
  Size size = const Size(390, 1600),
  bool dark = true,
}) async {
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    initialLocation: '/insights/save',
    reducedMotion: true,
    textScale: textScale,
    size: size,
    dark: dark,
    overrides: [
      if (premium) entitlementProvider.overrideWithValue(_premium),
      ...overrides,
    ],
  );
}

void main() {
  final five = [_food, _small, _subscription, _weekend, _category];

  shellTest('Set a budget on the biggest tip picks its category', (
    tester,
  ) async {
    await _open(tester, premium: true, overrides: [_reportOf(_report(five))]);
    await tester.tap(find.text('Set a budget'));
    await tester.pumpAndSettle();
    expect(
      GoRouterState.of(
        tester.element(find.byType(Scaffold).last),
      ).uri.toString(),
      Routes.budgetNewFor('food'),
    );
  });

  group('Free plan', () {
    shellTest('opens three tips and blurs the rest with count and total', (
      tester,
    ) async {
      await _open(
        tester,
        size: const Size(390, 3000),
        overrides: [_reportOf(_report(five))],
      );
      expect(find.text('Save more'), findsOneWidget);
      expect(find.text('Fewer food delivery orders'), findsOneWidget);
      expect(find.text('Small payments add up'), findsOneWidget);
      expect(find.text('Is netflix still worth it?'), findsOneWidget);
      // The locked ones keep their text blurred behind the card.
      expect(find.text('2 more tips · ₹1,350 a month'), findsOneWidget);
      expect(find.text('Unlock with Premium'), findsOneWidget);
      expect(find.text('See the payments'), findsNWidgets(3));
      // The headline counts every tip (#99): 1600+900+499+700+650.
      await tester.ensureVisible(find.byKey(const ValueKey('save-outcome')));
      expect(find.text('You could keep ₹4,349 a month'), findsOneWidget);
      expect(find.textContaining('5 small changes'), findsOneWidget);
      expect(find.textContaining('kept 18%'), findsOneWidget);
      // The largest open saving has the coloured card.
      expect(
        find.descendant(
          of: find.byType(BiggestTipCard),
          matching: find.text('Fewer food delivery orders'),
        ),
        findsOneWidget,
      );
    });

    shellTest('three tips or fewer: nothing is locked', (tester) async {
      await _open(
        tester,
        overrides: [
          _reportOf(_report([_food, _small, _subscription])),
        ],
      );
      expect(find.text('Unlock with Premium'), findsNothing);
      expect(find.text('See the payments'), findsNWidgets(3));
    });

    shellTest('Unlock opens the paywall', (tester) async {
      await _open(
        tester,
        size: const Size(390, 2400),
        overrides: [_reportOf(_report(five))],
      );
      await tester.tap(find.text('Unlock with Premium'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
    });
  });

  group('Free plan after "Not for me" (#211)', () {
    shellTest('a dismissal keeps its free place this month', (tester) async {
      await _open(
        tester,
        overrides: [_reportOf(_report(five.sublist(1), dismissed: 1))],
      );
      expect(find.text('See the payments'), findsNWidgets(2));
      expect(find.text('Is netflix still worth it?'), findsOneWidget);
      expect(find.textContaining('2 more tips'), findsOneWidget);
      expect(find.textContaining('No free tips are left'), findsNothing);
    });

    for (final used in [3, 4]) {
      shellTest('$used used: all locked, with a reason and Unlock', (
        tester,
      ) async {
        await _open(
          tester,
          overrides: [_reportOf(_report(five, dismissed: used))],
        );
        expect(find.text('See the payments'), findsNothing);
        expect(
          find.text(
            'No free tips are left this month. They open again next month.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('5 more tips'), findsOneWidget);
        expect(find.text('Unlock with Premium'), findsOneWidget);
        // The closing figures have no payments to open, so are not a button.
        expect(find.byKey(const ValueKey('save-outcome')), findsNothing);
        expect(find.textContaining('kept 18%'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    shellTest('with a tip open the closing total lists its payments', (
      tester,
    ) async {
      await _open(tester, overrides: [_reportOf(_report(five, dismissed: 2))]);
      final outcome = find.byKey(const ValueKey('save-outcome'));
      await tester.ensureVisible(outcome);
      await tester.tap(outcome);
      await tester.pumpAndSettle();
      expect(find.byType(TransactionsPage), findsOneWidget);
      // The list carries the name of the card it came from (#133).
      expect(
        tester
            .widget<TransactionsPage>(find.byType(TransactionsPage))
            .initial
            .title,
        'Save more',
      );
    });

    shellTest('Premium is not affected', (tester) async {
      await _open(
        tester,
        premium: true,
        size: const Size(390, 4000),
        overrides: [_reportOf(_report(five, dismissed: 3))],
      );
      expect(find.text('See the payments'), findsNWidgets(5));
      expect(find.textContaining('No free tips'), findsNothing);
    });
  });

  group('Premium plan', () {
    shellTest('every tip is open, with copy for each kind', (tester) async {
      final all = [
        _food,
        _small,
        _subscription,
        _weekend,
        _category,
        _salary,
        _cabs,
        _late,
      ];
      await _open(
        tester,
        premium: true,
        size: const Size(390, 4000),
        overrides: [_reportOf(_report(all))],
      );
      expect(find.text('Unlock with Premium'), findsNothing);
      expect(find.text('See the payments'), findsNWidgets(8));
      expect(find.textContaining('16 orders in the last 4 weeks'), findsOne);
      expect(find.textContaining('about ₹400 each'), findsOneWidget);
      expect(find.textContaining('74 payments under ₹100'), findsOneWidget);
      expect(find.textContaining('₹499 goes out each month'), findsOneWidget);
      expect(find.textContaining('seen in 4 months'), findsOneWidget);
      expect(find.text('Weekends cost more than weekdays'), findsOneWidget);
      expect(
        find.text(
          'About ₹1,125 a day on weekends against ₹600 a day on weekdays, '
          'over the last 4 weeks.',
        ),
        findsOneWidget,
      );
      expect(find.text('Shopping is above your usual'), findsOneWidget);
      expect(find.textContaining('Your usual is ₹10,000'), findsOneWidget);
      expect(
        find.text('Your first week after salary is the heaviest'),
        findsOneWidget,
      );
      expect(find.textContaining('last 3 salaries'), findsOneWidget);
      expect(find.text('Cabs where the metro runs'), findsOneWidget);
      expect(find.textContaining('6 cab rides at about ₹250'), findsOneWidget);
      expect(find.text('Late-night orders'), findsOneWidget);
      expect(find.textContaining('5 orders after 11 pm'), findsOneWidget);
    });

    shellTest('a single salary reads in the singular', (tester) async {
      final one = _tip(TipKind.afterSalaryWeek, 'salaryWeek', 480, const {
        'cycles': 1,
        'firstWeekPaise': 800000,
        'laterWeekPaise': 400000,
      });
      await _open(
        tester,
        premium: true,
        overrides: [
          _reportOf(_report([one])),
        ],
      );
      expect(find.textContaining('your last salary the first'), findsOne);
      expect(find.textContaining('One small change'), findsOneWidget);
    });
  });

  group('Savings rate', () {
    shellTest('is hidden without a savings rate, the tips still show', (
      tester,
    ) async {
      await _open(
        tester,
        overrides: [
          _reportOf(_report([_food], rate: null, reach: null)),
        ],
      );
      expect(find.textContaining('what you received'), findsNothing);
      expect(find.text('Fewer food delivery orders'), findsOneWidget);
    });

    shellTest('a subscription tip shows the payee\'s own name', (tester) async {
      final tip = SavingsTip(
        kind: TipKind.subscription,
        subject: 'acme fitness club',
        label: 'ACME Fitness Club',
        monthlySaving: const Paise(49900),
        evidenceTxnIds: const [1],
        facts: const {'amountPaise': 49900, 'months': 4},
      );
      await _open(
        tester,
        overrides: [
          _reportOf(_report([tip])),
        ],
      );
      expect(find.textContaining('ACME Fitness Club'), findsOneWidget);
    });

    for (final (rate, reach, text) in [
      (
        -40,
        -10,
        'Last month you spent 40% more than you received. One small change '
            'from your own payments would cut that to 10%.',
      ),
      (
        -40,
        5,
        'Last month you spent 40% more than you received. One small change '
            'from your own payments would have you keeping 5%.',
      ),
    ]) {
      shellTest('a loss is never "kept $rate%" (reach $reach)', (tester) async {
        await _open(
          tester,
          overrides: [
            _reportOf(_report([_food], rate: rate, reach: reach)),
          ],
        );
        expect(find.text(text), findsOneWidget);
        expect(find.textContaining('-'), findsNothing);
      });
    }

    shellTest('a loss that could end well ahead', (tester) async {
      await _open(
        tester,
        overrides: [
          _reportOf(_report([_food], rate: -20, reach: 140)),
        ],
      );
      expect(find.textContaining('keeping 140%'), findsOneWidget);
      // A loss is a percent over, never "-20%".
      expect(find.textContaining('spent 20% more'), findsOneWidget);
      expect(find.textContaining('-20%'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('States', () {
    shellTest('while the ledger is not settled: reading, no figures', (
      tester,
    ) async {
      await _open(
        tester,
        overrides: [_reportOf(_report(const [], settled: false))],
      );
      expect(find.text('Reading your messages'), findsOneWidget);
      expect(find.textContaining('You could keep'), findsNothing);
    });

    shellTest('under four weeks of data: an empty reason, not zeros', (
      tester,
    ) async {
      await _open(
        tester,
        overrides: [_reportOf(_report(const [], rate: null, reach: null))],
      );
      expect(find.text('Nothing to suggest yet'), findsOneWidget);
      expect(find.textContaining('four weeks of your payments'), findsOne);
      expect(find.textContaining('₹0'), findsNothing);
    });

    shellTest('loading shows a spinner message', (tester) async {
      final never = Completer<SavingsReport>();
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/insights/save',
        reducedMotion: true,
        settle: false,
        overrides: [savingsReportProvider.overrideWith((ref) => never.future)],
      );
      expect(find.text('Working out your tips'), findsOneWidget);
    });

    shellTest('an error offers a retry that reads again', (tester) async {
      var calls = 0;
      await _open(
        tester,
        overrides: [
          savingsReportProvider.overrideWith((ref) async {
            if (calls++ == 0) throw StateError('read failed');
            return _report([_food]);
          }),
        ],
      );
      expect(find.text('Could not work out your tips'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Fewer food delivery orders'), findsOneWidget);
    });
  });

  group('See the payments', () {
    final ledger = [
      entry(id: 1, counterparty: 'Swiggy'),
      entry(id: 2, counterparty: 'Zomato'),
      entry(id: 3, counterparty: 'Chaayos'),
    ];

    shellTest('lists exactly the tip\'s payments', (tester) async {
      await _open(
        tester,
        overrides: [
          ledgerOf(ledger),
          _reportOf(_report([_food])),
        ],
      );
      await tester.tap(find.text('See the payments'));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionsPage), findsOneWidget);
      expect(find.text('Fewer food delivery orders'), findsOneWidget);
      expect(find.byKey(const ValueKey('txn-row-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('txn-row-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('txn-row-3')), findsNothing);
    });

    final old = entry(
      id: 4,
      counterparty: 'Dominos',
      at: DateTime.utc(2024, 1, 5, 6),
    );
    final tipWithOld = _tip(
      TipKind.foodDelivery,
      'delivery',
      1600,
      const {'count': 16, 'totalPaise': 640000},
      ids: const [1, 4],
    );

    shellTest('Free: payments before the free window are locked', (
      tester,
    ) async {
      await _open(
        tester,
        overrides: [
          ledgerOf([...ledger, old]),
          _reportOf(_report([tipWithOld])),
        ],
      );
      await tester.tap(find.text('See the payments'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('txn-row-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('txn-row-4')), findsNothing);
      expect(find.byType(LockedCard), findsOneWidget);
      await tester.tap(find.text('Unlock with Premium'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('Free: only old payments shows just the locked card', (
      tester,
    ) async {
      await _open(
        tester,
        overrides: [
          ledgerOf([...ledger, old]),
          _reportOf(
            _report([
              _tip(
                TipKind.foodDelivery,
                'delivery',
                1600,
                const {'count': 16, 'totalPaise': 640000},
                ids: const [4],
              ),
            ]),
          ),
        ],
      );
      await tester.tap(find.text('See the payments'));
      await tester.pumpAndSettle();
      expect(find.text('No matches'), findsNothing);
      expect(find.byType(LockedCard), findsOneWidget);
    });

    shellTest('Premium: older payments are listed with no lock', (
      tester,
    ) async {
      await _open(
        tester,
        premium: true,
        overrides: [
          ledgerOf([...ledger, old]),
          _reportOf(_report([tipWithOld])),
        ],
      );
      await tester.tap(find.text('See the payments'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('txn-row-4')), findsOneWidget);
      expect(find.byType(LockedCard), findsNothing);
    });

    shellTest('a payment that is gone leaves the no-match state', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.transactionsFiltered(ids: const [98, 99]),
        reducedMotion: true,
        overrides: [ledgerOf(ledger)],
      );
      expect(find.text('No matches'), findsOneWidget);
    });
  });

  group('Not for me', () {
    shellTest('removes the tip now and the engine keeps it gone', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final now = DateTime.utc(2026, 12, 9, 6);
      Future<void> add(int daysAgo, String payee) => engine.database
          .into(engine.database.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: 40000,
              direction: 'debit',
              ledgerClass: 'spend',
              occurredAt: now.subtract(Duration(days: daysAgo)),
              bank: 'HDFC',
              method: 'upi',
              counterparty: Value(payee),
            ),
          );
      await tester.runAsync(() async {
        await add(60, 'Chaayos');
        for (final d in [2, 5, 9, 14]) {
          await add(d, 'Swiggy');
        }
        await engine.reclassify();
      });
      await pumpApp(
        tester,
        engine,
        initialLocation: '/insights/save',
        reducedMotion: true,
        size: const Size(390, 1600),
        overrides: [settledProvider.overrideWith((ref) => Stream.value(true))],
      );
      expect(find.text('Fewer food delivery orders'), findsOneWidget);
      await tester.tap(find.text('Not for me'));
      await tester.pumpAndSettle();
      expect(find.text('Fewer food delivery orders'), findsNothing);
      expect(find.text('Nothing to suggest yet'), findsOneWidget);
      final report = await tester.runAsync(() => engine.savingsTips(now));
      expect(report!.tips, isEmpty);
      // Stamped with the app's clock, so it uses a free place of this month.
      expect(report.dismissedThisMonth, 1);
    });
  });

  group('Edge cases', () {
    shellTest('large text on a small phone, light theme', (tester) async {
      await _open(
        tester,
        textScale: 2,
        dark: false,
        size: const Size(320, 568),
        overrides: [_reportOf(_report(five))],
      );
      await tester.scrollUntilVisible(
        find.text('Unlock with Premium'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });

    shellTest('a very large amount fits', (tester) async {
      final huge = _tip(TipKind.foodDelivery, 'delivery', 9999999, const {
        'count': 16,
        'totalPaise': 640000,
      });
      await _open(
        tester,
        size: const Size(320, 1000),
        overrides: [
          _reportOf(_report([huge])),
        ],
      );
      expect(tester.takeException(), isNull);
      expect(find.text('₹99,99,999'), findsOneWidget);
    });
  });

  group('uncategorised line', () {
    final line = find.byKey(const ValueKey('uncategorised-line'));

    Future<List<QuestionPeriod>> open(WidgetTester tester, int count) async {
      final seen = <QuestionPeriod>[];
      await _open(
        tester,
        overrides: [
          _reportOf(_report([_food])),
          uncategorisedCountProvider.overrideWith((ref, p) {
            seen.add(p);
            return AsyncData(count);
          }),
        ],
      );
      return seen;
    }

    shellTest('covers the last complete IST month', (tester) async {
      final seen = await open(tester, 4);
      expect(line, findsOneWidget);
      // The test clock is 9 Dec 2026, so the last complete month is November.
      expect(seen.last, (
        fromUtc: istDayStartUtc(2026, 11, 1),
        toUtc: istDayStartUtc(2026, 12, 1),
      ));
      expect(
        find.textContaining('4 payments left to categorise in Nov 2026'),
        findsOneWidget,
      );
    });

    shellTest('stays pinned at the top of the page while it scrolls', (
      tester,
    ) async {
      await _open(
        tester,
        size: const Size(390, 600),
        premium: true,
        overrides: [
          _reportOf(_report(five)),
          uncategorisedCountProvider.overrideWith(
            (ref, p) => const AsyncData(4),
          ),
        ],
      );
      final viewportTop = tester.getTopLeft(find.byType(CustomScrollView)).dy;
      // Under the header at first, not yet at the top.
      expect(tester.getTopLeft(line).dy, greaterThan(viewportTop));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pump();
      expect(line, findsOneWidget);
      expect(tester.getTopLeft(line).dy, viewportTop);
    });

    shellTest('hides at 0', (tester) async {
      await open(tester, 0);
      expect(line, findsNothing);
    });
  });
}
