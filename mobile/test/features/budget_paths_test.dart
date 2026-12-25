import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/categories.dart';
import 'package:fincy/widgets/amount_calc.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/features/budgets/budget_providers.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/widgets/amount_pad.dart';
import 'package:fincy/widgets/fincy_check.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/profile_harness.dart' show containerOf, settleReal;
import '../support/shell_harness.dart';

final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);
final l10n = lookupAppLocalizations(const Locale('en'));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  await settleReal(tester);
}

Future<void> _key(WidgetTester tester, String key) =>
    _tap(tester, find.byKey(ValueKey(key)));

Future<void> _type(WidgetTester tester, String value) async {
  for (final k in value.split('')) {
    await _key(tester, 'amount-key-$k');
  }
}

String _where(WidgetTester tester) => GoRouter.of(
  tester.element(find.byType(Scaffold).last),
).routerDelegate.currentConfiguration.last.matchedLocation;

Future<void> _open(
  WidgetTester tester,
  FincyEngine engine,
  String location, {
  bool premium = true,
  DateTime? now,
}) async {
  await pumpApp(
    tester,
    engine,
    initialLocation: location,
    reducedMotion: true,
    now: now,
    overrides: [if (premium) _premium],
  );
  await settleReal(tester);
}

Future<int> _trip(
  WidgetTester tester,
  FincyEngine engine, {
  DateTime? first,
  DateTime? last,
  int amount = 100000,
}) async => (await tester.runAsync(
  () => engine.saveCustomBudget(
    name: 'Trip',
    amount: Paise(amount),
    period: BudgetPeriod.dates,
    firstDay: first ?? DateTime.utc(2026, 12, 1),
    lastDay: last ?? DateTime.utc(2026, 12, 20),
    categories: ['food'],
  ),
))!;

Future<int> _spentOnFood(WidgetTester tester, FincyEngine engine) async {
  await tester.runAsync(
    () => engine.setBudget(category: 'food', monthlyPaise: 100),
  );
  return (await tester.runAsync(
    () => engine.budgetUsage(2026, 12),
  ))!.single.spent.value;
}

/// Fails the first read of the custom budgets.
class _BrokenBudgetRead extends QueryInterceptor {
  int reads = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (statement.contains('custom_budgets') && ++reads == 1) {
      throw StateError('broken');
    }
    return executor.runSelect(statement, args);
  }
}

void main() {
  group('A budget\'s page', () {
    shellTest('says how far over it is and leads to the new limit', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await _spentOnFood(tester, engine);
      await _open(
        tester,
        engine,
        Routes.budgetDetail((category: 'food', custom: null)),
      );
      expect(find.textContaining('over. '), findsOneWidget);
      await _tap(tester, find.text('Change limit'));
      expect(_where(tester), Routes.budgetEditPath);
      await _tap(tester, find.byType(BackButton));
      // Opened by its address: back goes to the tab.
      expect(find.text('Change limit'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 2000));
      await tester.pumpAndSettle();
      await _tap(tester, find.byType(BackButton));
      expect(_where(tester), Routes.budgets);
    });

    shellTest('a failed read can be tried again', (tester) async {
      final engine = await openEngine(tester);
      var reads = 0;
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.budgetDetail((category: null, custom: 1)),
        reducedMotion: true,
        overrides: [
          _premium,
          customBudgetUsageProvider.overrideWith((ref) async {
            if (++reads == 1) throw StateError('broken');
            return const <CustomBudgetUsage>[];
          }),
        ],
      );
      await settleReal(tester);
      expect(find.text('Your limits are safe.'), findsOneWidget);
      await _tap(tester, find.text('Try again'));
      expect(reads, 2);
      expect(find.text('Your limits are safe.'), findsNothing);
    });

    shellTest('Free is told older payments are not listed', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final id = await _trip(
        tester,
        engine,
        first: DateTime.utc(2026, 12, 1),
        last: DateTime.utc(2027, 5, 31),
      );
      await _open(
        tester,
        engine,
        Routes.budgetDetail((category: null, custom: id)),
        premium: false,
        now: DateTime.utc(2027, 5, 9, 6),
      );
      await tester.scrollUntilVisible(
        find.textContaining('Older payments are'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Older payments are'), findsOneWidget);
    });
  });

  group('Changing a limit', () {
    shellTest('a budget that is gone leads back to the tab', (tester) async {
      final engine = await openEngine(tester);
      await _open(tester, engine, Routes.budgetEdit('food'));
      await _tap(tester, find.text('See budgets'));
      expect(_where(tester), Routes.budgets);
    });

    shellTest('what is typed is what the line reads, down to the '
        'last rupee', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final spent = await _spentOnFood(tester, engine);
      await _open(tester, engine, Routes.budgetEdit('food'));
      await _tap(tester, find.byKey(const ValueKey('budget-amount')));
      // Clear, then type what was spent: nothing a day is left over.
      for (var i = 0; i < 9; i++) {
        await _key(tester, 'amount-key-${CalcKeys.backspace}');
      }
      await _type(tester, '${spent ~/ 100 + 1}');
      expect(find.textContaining('a day'), findsNothing);
      expect(find.textContaining('left'), findsOneWidget);
    });
  });

  group('New budget', () {
    shellTest('a budget whose limit cannot be read offers a retry', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      var reads = 0;
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.budgetEdit(null),
        reducedMotion: true,
        overrides: [
          budgetUsageProvider.overrideWith((ref) async {
            if (++reads == 1) throw StateError('broken');
            return const <BudgetUsage>[];
          }),
        ],
      );
      await settleReal(tester);
      expect(find.text('Your limits are safe.'), findsOneWidget);
      await _tap(tester, find.text('Try again'));
      expect(reads, 2);
      expect(find.text('Your limits are safe.'), findsNothing);
    });

    shellTest('a custom budget that cannot be read offers a retry', (
      tester,
    ) async {
      final broken = _BrokenBudgetRead();
      final engine = (await tester.runAsync(
        () => openMemoryEngine(
          executor: NativeDatabase.memory().interceptWith(broken),
        ),
      ))!;
      addTearDown(() => tester.runAsync(engine.close));
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.budgetNewFor(null, custom: 1),
        reducedMotion: true,
      );
      await settleReal(tester);
      expect(find.text('Your limits are safe.'), findsOneWidget);
      await _tap(tester, find.text('Try again'));
      expect(broken.reads, greaterThan(1));
      // Read this time, and gone: back to the tab.
      expect(_where(tester), Routes.budgets);
    });

    shellTest('a custom budget that is gone leaves for the tab', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _open(tester, engine, Routes.budgetNewFor(null, custom: 999));
      expect(_where(tester), Routes.budgets);
    });

    shellTest('back steps out: amount, form, choice, page', (tester) async {
      final engine = await openEngine(tester);
      await _open(tester, engine, Routes.budgetNew);
      await _tap(tester, find.text('Custom'));
      await tester.enterText(find.byKey(const ValueKey('budget-name')), 'Eat');
      await _tap(tester, find.text('Food'));
      await _tap(tester, find.text('Set the amount'));
      expect(find.byType(AmountPad), findsOneWidget);
      // The system's back gesture.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('budget-name')), findsOneWidget);
      await _tap(tester, find.byType(BackButton));
      expect(find.byKey(const ValueKey('budget-name')), findsNothing);
      await _tap(tester, find.byType(BackButton));
      expect(_where(tester), Routes.budgets);
    });

    shellTest('back from a custom budget\'s form leaves it unchanged', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final id = await _trip(tester, engine);
      await _open(tester, engine, Routes.budgetNewFor(null, custom: id));
      await tester.enterText(
        find.byKey(const ValueKey('budget-name')),
        'Other',
      );
      await _tap(tester, find.byType(BackButton));
      expect(_where(tester), Routes.budgets);
      final kept = (await tester.runAsync(engine.customBudgets))!.single;
      expect(kept.name, 'Trip');
    });

    shellTest('more categories brings out the rest', (tester) async {
      final engine = await openEngine(tester);
      await _open(tester, engine, Routes.budgetNew);
      final last = categoryLabel(l10n, kCategories[9]);
      expect(find.text(last), findsNothing);
      await _key(tester, 'budget-more-categories');
      expect(find.text(last), findsOneWidget);
    });

    shellTest('the suggested amount can be taken back after typing', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await _open(
        tester,
        engine,
        Routes.budgetNew,
        now: DateTime.utc(2027, 1, 9, 6),
      );
      String total() =>
          tester.widget<Text>(find.byKey(const ValueKey('amount-total'))).data!;
      final offered = total();
      await _type(tester, '7');
      expect(total(), isNot(offered));
      await _key(tester, 'budget-use-suggestion');
      expect(total(), offered);
    });

    shellTest('Undo after making a custom budget removes it', (tester) async {
      final engine = await openEngine(tester);
      await _open(tester, engine, Routes.budgets);
      await _tap(tester, find.byTooltip('Add a budget'));
      await _tap(tester, find.text('Custom'));
      await tester.enterText(find.byKey(const ValueKey('budget-name')), 'Eat');
      await _tap(tester, find.text('Food'));
      await _tap(tester, find.text('Set the amount'));
      await _type(tester, '900');
      await _tap(tester, find.text('Save budget'));
      expect(await tester.runAsync(engine.customBudgets), hasLength(1));
      await _tap(tester, find.text('Undo'));
      expect(await tester.runAsync(engine.customBudgets), isEmpty);
    });

    shellTest('an Undo that fails says so', (tester) async {
      final engine = (await tester.runAsync(openMemoryEngine))!;
      await _open(tester, engine, Routes.budgets);
      await _tap(tester, find.byTooltip('Add a budget'));
      await _type(tester, '900');
      await _tap(tester, find.text('Save budget'));
      await tester.runAsync(engine.close);
      await _tap(tester, find.text('Undo'));
      expect(
        find.textContaining('Could not remove the budget'),
        findsOneWidget,
      );
    });

    shellTest('a delete that fails keeps the budget and says so', (
      tester,
    ) async {
      final engine = (await tester.runAsync(openMemoryEngine))!;
      final id = await _trip(tester, engine);
      await _open(tester, engine, Routes.budgetNewFor(null, custom: id));
      await tester.runAsync(engine.close);
      await _tap(tester, find.text('Remove budget'));
      await _tap(tester, find.text('Remove'));
      expect(
        find.textContaining('Could not remove the budget'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('budget-name')), findsOneWidget);
    });

    shellTest('fixed dates are asked for, picked, and capped at ten years', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _open(tester, engine, Routes.budgetNew);
      await _tap(tester, find.text('Custom'));
      await tester.enterText(find.byKey(const ValueKey('budget-name')), 'Long');
      await _tap(tester, find.text('Food'));
      await _tap(tester, find.text('Dates'));
      await _tap(tester, find.text('Set the amount'));
      expect(find.text('Choose the dates'), findsWidgets);
      expect(find.byType(AmountPad), findsNothing);

      await _key(tester, 'budget-pick-dates');
      await _key(tester, 'date-day-9');
      await _key(tester, 'date-title');
      for (var i = 0; i < 10; i++) {
        await _key(tester, 'date-next');
      }
      await _key(tester, 'date-month-12');
      await _key(tester, 'date-day-30');
      await _key(tester, 'date-done');
      expect(find.text('9 Dec to 30 Dec'), findsOneWidget);
      await _tap(tester, find.text('Set the amount'));
      expect(find.textContaining('shorter run'), findsOneWidget);
      expect(find.byType(AmountPad), findsNothing);
    });

    shellTest('a payee is ticked on its box, and a search can find none', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: unbrandedMessages);
      await _open(tester, engine, Routes.budgetNew);
      await _tap(tester, find.text('Custom'));
      await _tap(tester, find.text('Add payees'));
      await _tap(tester, find.byType(FincyCheck).first);
      expect(find.text('Done, 1 chosen'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.textContaining('zzz'), findsNWidgets(2));
    });
  });

  group('Budgets tab', () {
    for (final premium in [true, false]) {
      shellTest('a category offered when there is none opens '
          '${premium ? 'its new budget' : 'the paywall'}', (tester) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        // A month on, so there is a suggestion to stand above the rows.
        await _open(
          tester,
          engine,
          Routes.budgets,
          premium: premium,
          now: DateTime.utc(2027, 1, 9, 6),
        );
        await tester.scrollUntilVisible(
          find.widgetWithText(ListRow, 'Food'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await _tap(tester, find.widgetWithText(ListRow, 'Food'));
        if (premium) {
          expect(_where(tester), Routes.budgetNew);
        } else {
          expect(find.byType(PaywallPage), findsOneWidget);
        }
      });
    }

    shellTest('the month\'s card says over or left, and another can be added', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 100));
      await _open(tester, engine, Routes.budgets);
      expect(find.text('You are over by'), findsOneWidget);
      expect(find.textContaining('over your'), findsOneWidget);

      final spent = (await tester.runAsync(
        () => engine.budgetUsage(2026, 12),
      ))!.single.spent.value;
      await tester.runAsync(() => engine.setBudget(monthlyPaise: spent));
      containerOf(tester).invalidate(budgetUsageProvider);
      await settleReal(tester);
      expect(find.text('You are over by'), findsNothing);
      expect(find.textContaining('left of'), findsOneWidget);

      await _tap(tester, find.text('Add a budget').last);
      expect(_where(tester), Routes.budgetNew);
    });
  });
}
