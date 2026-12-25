import 'dart:async';

import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/categories.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/budgets/budget_providers.dart';
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy/widgets/amount_pad.dart';
import 'package:fincy/widgets/drag_line_chart.dart';
import 'package:fincy/widgets/fincy_chip.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/app/routes.dart';
import 'package:go_router/go_router.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

const _premium = Entitlement(premium: true);

class _Plan extends Notifier<Entitlement> {
  @override
  Entitlement build() => Entitlement.free;

  void set(Entitlement e) => state = e;
}

final _planProvider = NotifierProvider<_Plan, Entitlement>(_Plan.new);

Future<void> _openNew(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Add a budget'));
  await tester.pumpAndSettle();
}

/// Taps [finder], scrolling it into view first.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Types [value] on the number pad.
Future<void> _type(WidgetTester tester, String value) async {
  for (final key in value.split('')) {
    await _tap(tester, find.byKey(ValueKey('amount-key-$key')));
  }
}

Future<void> _enter(WidgetTester tester, String value) async {
  await _type(tester, value);
  await _tap(tester, find.text('Save budget'));
}

String _where(WidgetTester tester) => GoRouter.of(
  tester.element(find.byType(Scaffold).last),
).routerDelegate.currentConfiguration.last.matchedLocation;

Finder _card(Object key) => find.byKey(ValueKey('budget-card-$key'));

void main() {
  group('New budget number pad', () {
    void padAboveSave(WidgetTester tester) {
      final save = tester.getRect(find.text('Save budget'));
      for (final key in ['1', '7', '0']) {
        final rect = tester.getRect(find.byKey(ValueKey('amount-key-$key')));
        expect(rect.bottom, lessThanOrEqualTo(save.top), reason: key);
      }
    }

    shellTest('the whole pad is in view without scrolling', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
      );
      padAboveSave(tester);
      expect(
        find.ancestor(
          of: find.byType(AmountPad),
          matching: find.byType(ListView),
        ),
        findsNothing,
      );
    });

    shellTest('a small phone at large text scrolls the pad instead', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        size: smallPhone,
        textScale: 2,
        reducedMotion: true,
      );
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('amount-key-0')),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Budgets tab', () {
    shellTest('the silk card says what may be spent a day', (tester) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 4000000));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      // 40,000 over the 23 days left of December.
      expect(find.text('You can spend'), findsOneWidget);
      expect(
        find.text('a day until 31 Dec and stay inside your ₹40,000.'),
        findsOneWidget,
      );
      await _tap(tester, find.text('You can spend'));
      expect(_where(tester), Routes.budgetDetailPath);
    });

    shellTest('category budgets alone are added up on the card', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await tester.runAsync(() async {
        await engine.setBudget(category: 'food', monthlyPaise: 1000000);
        await engine.setBudget(category: 'kids', monthlyPaise: 2000000);
      });
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      expect(find.textContaining('inside your ₹30,000'), findsOneWidget);
      expect(find.text('2 budgets'), findsOneWidget);
    });

    shellTest('cards show what is left or over, and open the budget', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: unbrandedMessages);
      await tester.runAsync(() async {
        await engine.setBudget(category: 'other', monthlyPaise: 100);
        await engine.setBudget(category: 'zzz', monthlyPaise: 100000000);
      });
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      expect(find.text('over the ₹1 limit'), findsOneWidget);
      expect(find.text('left of ₹10,00,000'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      expect(find.text('Zzz'), findsOneWidget);
      await _tap(tester, _card('zzz'));
      expect(_where(tester), Routes.budgetDetailPath);
      expect(find.text('Zzz'), findsOneWidget);
    });

    shellTest('a card uses the shared icon, custom categories included', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final made = (await tester.runAsync(
        () => engine.createCategory(name: 'Pets', icon: 'pets', colorIndex: 1),
      ))!;
      CustomCategories.put(made);
      addTearDown(CustomCategories.clear);
      await tester.runAsync(() async {
        await engine.setBudget(category: 'groceries', monthlyPaise: 100000000);
        await engine.setBudget(category: made.id, monthlyPaise: 100000000);
      });
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      expect(find.byIcon(categoryIcon('groceries')), findsOneWidget);
      final custom = tester.widget<Icon>(find.byIcon(categoryIcon(made.id)));
      expect(custom.icon, isNot(Icons.tag_rounded));
    });

    shellTest('re-reads when the ledger changes', (tester) async {
      final engine = await openEngine(tester);
      final ledger = StreamController<List<LedgerEntry>>();
      addTearDown(ledger.close);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        overrides: [ledgerProvider.overrideWith((ref) => ledger.stream)],
      );
      ledger.add([]);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('No budgets yet'), findsOneWidget);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 100000000));
      ledger.add([]);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('You can spend'), findsOneWidget);
    });

    shellTest('Free shows a locked card that opens the paywall', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 4000000));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      expect(find.text('Category budgets are on Premium'), findsOneWidget);
      await _tap(tester, find.text('Unlock with Premium'));
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('loading state', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        overrides: [
          budgetUsageProvider.overrideWith(
            (ref) => Completer<List<BudgetUsage>>().future,
          ),
        ],
      );
      expect(find.text('Reading your budgets'), findsOneWidget);
    });

    shellTest('error offers a retry', (tester) async {
      final engine = await openEngine(tester);
      var calls = 0;
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        overrides: [
          budgetUsageProvider.overrideWith((ref) async {
            calls++;
            if (calls == 1) throw StateError('boom');
            return <BudgetUsage>[];
          }),
        ],
      );
      expect(find.text('Your limits are safe.'), findsOneWidget);
      await _tap(tester, find.text('Try again'));
      expect(find.text('No budgets yet'), findsOneWidget);
    });
  });

  group('New budget page', () {
    shellTest('an amount of nothing or too much is refused', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
      );
      await _tap(tester, find.text('Save budget'));
      expect(find.textContaining('Enter an amount above zero'), findsOneWidget);
      await _type(tester, '99999999');
      await _tap(tester, find.text('Save budget'));
      expect(await tester.runAsync(engine.budgets), isEmpty);
      expect(find.textContaining('Enter an amount above zero'), findsOneWidget);
    });

    shellTest('saves an overall budget, returns and can be undone', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      await _openNew(tester);
      await _enter(tester, '1500.50');
      final saved = (await tester.runAsync(engine.budgets))!;
      expect(saved.single.category, isNull);
      expect(saved.single.monthlyLimit, const Paise(150050));
      expect(find.text('New budget'), findsNothing);
      expect(find.text('Budget saved'), findsOneWidget);
      await _tap(tester, find.text('Undo'));
      expect(await tester.runAsync(engine.budgets), isEmpty);
      expect(find.text('No budgets yet'), findsOneWidget);
    });

    shellTest('a deep link leaves to the Budgets tab', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
      );
      await _enter(tester, '100');
      expect(find.text('New budget'), findsNothing);
      expect(find.text('Budgets'), findsWidgets);
    });

    shellTest('Free: a category or Custom opens the paywall', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
      );
      expect(find.byIcon(Icons.lock_outline), findsWidgets);
      for (final chip in ['Food', 'Custom']) {
        await _tap(tester, find.text(chip));
        expect(find.byType(PaywallPage), findsOneWidget);
        await _tap(tester, find.byKey(const ValueKey('premium-back')));
      }
    });

    shellTest('Undo after saving over a budget puts the old limit back', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      await _openNew(tester);
      // One is made behind the open page, so Save writes over it.
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 90000));
      await _enter(tester, '1500');
      await _tap(tester, find.text('Undo'));
      final saved = (await tester.runAsync(engine.budgets))!;
      expect(saved.single.monthlyLimit, const Paise(90000));
    });

    shellTest('a category that has a budget opens to be changed, not made', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(
        () => engine.setBudget(category: 'food', monthlyPaise: 200000),
      );
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.budgetNewFor('food'),
        reducedMotion: true,
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      expect(find.text('New budget'), findsNothing);
      expect(find.text('Food budget'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('amount-total'))).data,
        '₹2,000',
      );
    });

    shellTest('a category from a link is the picked chip', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        // Past the first few chips.
        initialLocation: Routes.budgetNewFor(kCategories[9]),
        reducedMotion: true,
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      expect(
        tester
            .widgetList<FincyChip>(find.byType(FincyChip))
            .where((c) => c.selected)
            .map((c) => c.category),
        [kCategories[9]],
      );
    });

    shellTest('Premium: saves a category budget', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      expect(find.byIcon(Icons.lock_outline), findsNothing);
      await _tap(tester, find.text('Food'));
      await _enter(tester, '2000');
      final saved = (await tester.runAsync(engine.budgets))!;
      expect(saved.single.category, 'food');
      expect(saved.single.monthlyLimit, const Paise(200000));
    });

    shellTest('a lapsed Save never writes, nor turns into the overall', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 5000000));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
        overrides: [
          entitlementProvider.overrideWith((ref) => ref.watch(_planProvider)),
        ],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmountPad)),
      );
      container.read(_planProvider.notifier).set(_premium);
      await tester.pump();
      await _tap(tester, find.text('Food'));
      container.read(_planProvider.notifier).set(Entitlement.free);
      await tester.pump();
      await _type(tester, '2000');
      // Save, go back from the paywall, Save again.
      for (var i = 0; i < 2; i++) {
        await _tap(tester, find.text('Save budget'));
        expect(find.byType(PaywallPage), findsOneWidget);
        await _tap(tester, find.byKey(const ValueKey('premium-back')));
      }
      final saved = (await tester.runAsync(engine.budgets))!;
      expect(saved.single.category, isNull);
      expect(saved.single.monthlyLimit, const Paise(5000000));
    });

    shellTest('a choice that has a budget is not offered again', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() async {
        await engine.setBudget(monthlyPaise: 5000);
        await engine.setBudget(category: 'food', monthlyPaise: 5000);
      });
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      expect(find.text('Food'), findsNothing);
      expect(find.text('Overall'), findsNothing);
      // Nothing picked, so nothing is saved.
      await _enter(tester, '300');
      expect(find.text('Choose what it applies to'), findsOneWidget);
      expect(await tester.runAsync(engine.budgets), hasLength(2));
    });

    shellTest('a failed save shows an error and stays', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
        overrides: [
          saveBudgetProvider.overrideWithValue(
            ({category, required monthlyPaise}) async =>
                throw StateError('broken'),
          ),
        ],
      );
      await _enter(tester, '100');
      expect(
        find.text('Could not save the budget. Try again.'),
        findsOneWidget,
      );
      expect(find.byType(AmountPad), findsOneWidget);
    });
  });

  group('Custom budgets', () {
    Future<void> build(WidgetTester tester) async {
      await _tap(tester, find.text('Custom'));
      // Nothing yet: each missing part is asked for in turn.
      await _tap(tester, find.text('Set the amount'));
      expect(find.text('Give the budget a name'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('budget-name')),
        'Eating out',
      );
      await tester.pump();
      await _tap(tester, find.text('Set the amount'));
      expect(find.text('Choose a category or a payee'), findsOneWidget);
    }

    shellTest('is built from a category and a payee, then matches the '
        'payments it opens', (tester) async {
      final engine = await openEngine(tester, messages: unbrandedMessages);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      await _openNew(tester);
      await build(tester);
      await _tap(tester, find.text('Add payees'));
      await tester.enterText(find.byType(TextField), 'ramesh');
      await tester.pumpAndSettle();
      await _tap(tester, find.text('RAMESH STALL'));
      await _tap(tester, find.text('Done, 1 chosen'));
      await _tap(tester, find.text('Week'));
      await _tap(tester, find.text('Month'));
      await _tap(tester, find.text('Set the amount'));
      await _enter(tester, '5000');

      final budget = (await tester.runAsync(engine.customBudgets))!.single;
      expect(budget.name, 'Eating out');
      expect(budget.period, BudgetPeriod.month);
      expect(budget.payees, ['ramesh stall']);
      final usage = (await tester.runAsync(
        () => engine.customBudgetUsage(DateTime.utc(2026, 12, 9, 6)),
      ))!.single;
      expect(usage.spent.value, greaterThan(0));

      await _tap(tester, _card(budget.id));
      expect(find.text('Eating out'), findsOneWidget);
      // The rows add up to the figure the engine counts.
      final rows = tester.widgetList<TransactionRow>(
        find.byType(TransactionRow),
      );
      expect(
        rows.fold(0, (sum, r) => sum + r.entry.amount.value),
        usage.spent.value,
      );
      expect(find.text('1 payment'), findsOneWidget);
      expect(find.byType(DragLineChart), findsOneWidget);
    });

    shellTest('takes a shop once, with every name its payments give it', (
      tester,
    ) async {
      final engine = await openEngine(
        tester,
        messages: [
          fixtureSms('hdfc_upi_sent', receivedAt: DateTime.utc(2026, 12, 6)),
          fixtureSms(
            'sbi_upi_debit',
            receivedAt: DateTime.utc(2026, 12, 7),
            rename: {'CHAI POINT': 'SWIGGY LIMITED'},
          ),
        ],
      );
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      await _openNew(tester);
      await build(tester);
      await _tap(tester, find.text('Add payees'));
      await _tap(tester, find.text('Swiggy'));
      await _tap(tester, find.text('Done, 1 chosen'));
      await _tap(tester, find.text('Set the amount'));
      await _enter(tester, '5000');
      final budget = (await tester.runAsync(engine.customBudgets))!.single;
      expect(budget.payees, unorderedEquals(['swiggy', 'swiggy limited']));
    });

    shellTest('takes fixed dates and is edited and removed', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final id = (await tester.runAsync(
        () => engine.saveCustomBudget(
          name: 'Trip',
          amount: const Paise(100000),
          period: BudgetPeriod.dates,
          firstDay: DateTime.utc(2026, 12, 1),
          lastDay: DateTime.utc(2026, 12, 3),
          categories: ['food'],
        ),
      ))!;
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.budgetNewFor(null, custom: id),
        reducedMotion: true,
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      expect(find.text('Edit budget'), findsOneWidget);
      expect(find.text('1 Dec to 3 Dec'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('budget-pick-dates')));
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Set the amount'));
      await _tap(tester, find.text('Save budget'));
      final saved = (await tester.runAsync(engine.customBudgets))!.single;
      expect(saved.id, id);
      expect(saved.amount, const Paise(100000));

      GoRouter.of(
        tester.element(find.byType(Scaffold).last),
      ).go(Routes.budgetNewFor(null, custom: id));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Remove budget'));
      expect(find.text('Remove Trip budget?'), findsOneWidget);
      await _tap(tester, find.text('Keep'));
      expect(await tester.runAsync(engine.customBudgets), hasLength(1));
      await _tap(tester, find.text('Remove budget'));
      await _tap(tester, find.text('Remove'));
      expect(await tester.runAsync(engine.customBudgets), isEmpty);
      expect(find.text('Budget removed'), findsOneWidget);
    });

    shellTest('outlive Premium: listed, shown and removable, not saved', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await tester.runAsync(
        () => engine.saveCustomBudget(
          name: 'Old one',
          amount: const Paise(100000),
          period: BudgetPeriod.week,
          categories: ['food'],
        ),
      );
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      expect(find.text('Old one'), findsOneWidget);
      expect(find.textContaining('This week'), findsOneWidget);
      await _tap(tester, find.text('Old one'));
      await _tap(tester, find.byTooltip('Edit budget'));
      await _tap(tester, find.text('Set the amount'));
      await _tap(tester, find.text('Save budget'));
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('a failed save says so', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
        overrides: [
          entitlementProvider.overrideWithValue(_premium),
          saveCustomBudgetProvider.overrideWithValue(
            ({
              id,
              required name,
              required paise,
              required period,
              firstDay,
              lastDay,
              required categories,
              required payees,
            }) async => throw StateError('broken'),
          ),
        ],
      );
      await build(tester);
      await _tap(tester, find.text('Food'));
      await _tap(tester, find.text('Set the amount'));
      await _enter(tester, '100');
      expect(
        find.text('Could not save the budget. Try again.'),
        findsOneWidget,
      );
    });

    shellTest('back goes a step at a time', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      await _tap(tester, find.text('Custom'));
      await _tap(tester, find.text('Add payees'));
      expect(find.text('Choose payees'), findsOneWidget);
      await _tap(tester, find.byType(BackButton));
      expect(find.text('Custom budget'), findsOneWidget);
      await _tap(tester, find.byType(BackButton));
      expect(find.text('New budget'), findsOneWidget);
    });
  });

  group('Budget detail', () {
    shellTest('a day on the line shows that day, then all again', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 100000000));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/detail',
        reducedMotion: true,
      );
      expect(find.textContaining('At this pace December'), findsOneWidget);
      final chart = tester.getRect(find.byType(DragLineChart));
      // The first day of the month had no payment.
      await tester.tapAt(Offset(chart.left + 1, chart.center.dy));
      await tester.pumpAndSettle();
      expect(find.text('No payments this day'), findsOneWidget);
      await _tap(tester, find.text('All days'));
      expect(find.text('No payments this day'), findsNothing);
    });

    shellTest('a budget that is gone says so', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/detail?custom=9',
        reducedMotion: true,
      );
      await _tap(tester, find.text('See budgets'));
      expect(find.text('No budgets yet'), findsOneWidget);
    });
  });

  shellTest('a category offers what its past months came to', (tester) async {
    final engine = await openEngine(tester);
    await tester.runAsync(() async {
      await engine.addManualExpense(
        amount: const Paise(200000),
        occurredAt: DateTime.utc(2026, 11, 1, 6),
        label: 'Swiggy',
        category: 'food',
      );
    });
    await pumpApp(
      tester,
      engine,
      initialLocation: Routes.budgets,
      reducedMotion: true,
      overrides: [entitlementProvider.overrideWithValue(_premium)],
    );
    final row = find.text('Usually about ₹2,000');
    await _tap(tester, row);
    final link = find.byKey(const ValueKey('budget-use-suggestion'));
    await _tap(tester, link);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('amount-total'))).data,
      '₹2,000',
    );
  });

  group('Edit and remove', () {
    Future<void> remove(WidgetTester tester) async {
      await _tap(tester, find.text('Remove budget'));
      await _tap(tester, find.text('Remove'));
    }

    shellTest('a new limit is saved from the pencil', (tester) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 4000000));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/detail',
        reducedMotion: true,
      );
      await _tap(tester, find.byTooltip('Edit budget'));
      expect(find.text('Overall budget'), findsOneWidget);
      await _tap(tester, find.text('₹42,000'));
      await _tap(tester, find.text('Save budget'));
      final saved = (await tester.runAsync(engine.budgets))!;
      expect(saved.single.monthlyLimit, const Paise(4200000));
      expect(_where(tester), Routes.budgetDetailPath);
    });

    shellTest('the overall budget goes after a confirm', (tester) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 4000000));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/edit',
        reducedMotion: true,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.text('Remove budget')),
      );
      // Profile and Year view read this one.
      container.listen(overallBudgetProvider, (_, _) {});
      await _tap(tester, find.text('Remove budget'));
      expect(find.text('Remove Overall budget?'), findsOneWidget);
      await _tap(tester, find.text('Keep'));
      expect(await tester.runAsync(engine.budgets), hasLength(1));

      await remove(tester);
      expect(await tester.runAsync(engine.budgets), isEmpty);
      expect(find.text('No budgets yet'), findsOneWidget);
      expect(find.text('Budget removed'), findsOneWidget);
      expect(container.read(overallBudgetProvider).value, 0);
    });

    shellTest('Free can remove, but not change, a category budget', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(
        () => engine.setBudget(category: 'food', monthlyPaise: 100000),
      );
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/edit?category=food',
        reducedMotion: true,
      );
      await _tap(tester, find.text('Save budget'));
      expect(find.byType(PaywallPage), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('premium-back')));
      await remove(tester);
      expect(await tester.runAsync(engine.budgets), isEmpty);
    });

    shellTest('a failed save or removal says so and stays', (tester) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 100000));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/edit',
        reducedMotion: true,
        overrides: [
          saveBudgetProvider.overrideWithValue(
            ({category, required monthlyPaise}) async =>
                throw StateError('broken'),
          ),
        ],
      );
      // An amount is there, so the pad waits for a tap (#244).
      expect(find.byKey(const ValueKey('budget-pad')), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('budget-amount-edit')));
      await _tap(tester, find.byKey(const ValueKey('amount-key-0')));
      expect(find.text('The total must be more than zero.'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('amount-key-5')));
      await _tap(tester, find.text('Save budget'));
      expect(
        find.text('Could not save the budget. Try again.'),
        findsOneWidget,
      );
      await remove(tester);
      expect(
        find.text('Could not remove the budget. Try again.'),
        findsOneWidget,
      );
      expect(await tester.runAsync(engine.budgets), hasLength(1));
    });
  });

  group('edge cases', () {
    for (final path in [
      '/budgets',
      '/budget/new',
      '/budget/detail',
      '/budget/edit',
    ]) {
      for (final dark in [true, false]) {
        for (final scale in [1.0, 2.0]) {
          shellTest(
            '$path at 320 x 568, scale $scale, ${dark ? 'dark' : 'light'}',
            (tester) async {
              final engine = await openEngine(tester, messages: sampleMessages);
              await tester.runAsync(() async {
                await engine.setBudget(monthlyPaise: 99999999999);
                await engine.setBudget(
                  category: 'entertainment',
                  monthlyPaise: 100,
                );
                await engine.saveCustomBudget(
                  name: 'A very long budget name indeed',
                  amount: const Paise(100),
                  period: BudgetPeriod.week,
                  categories: ['food'],
                );
              });
              await pumpApp(
                tester,
                engine,
                initialLocation: path,
                dark: dark,
                textScale: scale,
                size: smallPhone,
                reducedMotion: true,
              );
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  });
}
