import 'dart:async';

import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/categories.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/budgets/budget_amount.dart';
import 'package:fincy/features/budgets/budget_providers.dart';
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/fincy_card.dart';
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

void main() {
  group('parseBudgetPaise', () {
    test('parses whole rupees and paise with integer maths', () {
      expect(parseBudgetPaise('1500'), 150000);
      expect(parseBudgetPaise(' 1500.5 '), 150050);
      expect(parseBudgetPaise('0.07'), 7);
      expect(parseBudgetPaise('10000000'), maxBudgetPaise);
      expect(parseBudgetPaise('5.'), 500);
      expect(parseBudgetPaise('1500.'), 150000);
      expect(parseBudgetPaise('.5'), 50);
      expect(parseBudgetPaise('.05'), 5);
    });

    test('rejects blank, zero, negative, malformed and too large', () {
      for (final bad in [
        '',
        '  ',
        '0',
        '0.00',
        '-5',
        '1e3',
        '1,000',
        '1.234',
        '.',
        '..5',
        '5..',
        'abc',
        '10000000.01',
        '123456789',
      ]) {
        expect(parseBudgetPaise(bad), isNull, reason: bad);
      }
    });
  });

  group('Budgets tab', () {
    shellTest('the left amount sits flush right; the title scrolls away', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        size: const Size(360, 640),
        overrides: [
          entitlementProvider.overrideWithValue(_premium),
          budgetUsageProvider.overrideWith(
            (ref) async => const [
              BudgetUsage(
                category: null,
                limit: Paise(7500000),
                spent: Paise(3715400),
              ),
              BudgetUsage(
                category: 'groceries',
                limit: Paise(1800000),
                spent: Paise(145300),
              ),
            ],
          ),
        ],
      );
      final left = tester.getRect(find.text('₹16,547 left'));
      final panel = tester.getRect(
        find.ancestor(
          of: find.text('Groceries'),
          matching: find.byType(FincyCard),
        ),
      );
      // Panel padding is 20 (#80): the amount ends at the inner edge.
      expect(panel.right - left.right, lessThanOrEqualTo(LitTokens.padX + 1));
      final title = find.byTooltip('Add a budget');
      final top = tester.getTopLeft(title).dy;
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(title).dy, lessThan(top));
    });

    shellTest('empty state offers to set a budget', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      expect(find.text('No budgets yet'), findsOneWidget);
      await tester.tap(find.text('Set a budget'));
      await tester.pumpAndSettle();
      expect(find.text('New budget'), findsOneWidget);
    });

    shellTest('the plus control opens the new-budget page', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      await _openNew(tester);
      expect(find.text('New budget'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('No budgets yet'), findsOneWidget);
    });

    shellTest('shows overall gauge and category rows', (tester) async {
      final engine = await openEngine(tester, messages: unbrandedMessages);
      await tester.runAsync(() async {
        await engine.setBudget(monthlyPaise: 100000000);
        await engine.setBudget(category: 'other', monthlyPaise: 100);
        await engine.setBudget(category: 'zzz', monthlyPaise: 100000000);
      });
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      expect(find.textContaining('left of'), findsOneWidget);
      expect(find.textContaining(' left'), findsWidgets);
      expect(find.text('By category'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      expect(find.text('Zzz'), findsOneWidget);
      expect(find.textContaining(' over'), findsWidgets);
    });

    shellTest('an overall budget alone shows no category section', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 100));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      expect(find.textContaining('over your'), findsWidgets);
      expect(find.text('By category'), findsNothing);
    });

    shellTest('only category budgets show no gauge', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await tester.runAsync(
        () => engine.setBudget(category: 'food', monthlyPaise: 100000000),
      );
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      expect(find.text('Food'), findsOneWidget);
      expect(find.textContaining('left of'), findsNothing);
    });

    shellTest('a category row uses the shared icon, custom ones included', (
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
      expect(
        custom.color,
        categoryColor(tester.element(find.byWidget(custom)), made.id),
      );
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
      expect(find.text('No budgets yet'), findsOneWidget);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 100000000));
      ledger.add(const []);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.textContaining('left of'), findsOneWidget);
    });

    shellTest('shows the month caption and the daily allowance', (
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
      expect(find.text('December · 9 of 31 days'), findsOneWidget);
      expect(find.textContaining('a day for 23 days'), findsOneWidget);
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
      // Scroll the card's button out from under the floating nav.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unlock with Premium'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('the gauge and dot bars fill in with motion on', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await tester.runAsync(() async {
        await engine.setBudget(monthlyPaise: 100000);
        for (final c in [
          'food',
          'shopping',
          'other',
          'transport',
          'groceries',
        ]) {
          await engine.setBudget(category: c, monthlyPaise: 100000);
        }
      });
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      expect(find.text('By category'), findsOneWidget);
    });

    shellTest('loading and error states', (tester) async {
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
        overrides: [
          budgetUsageProvider.overrideWith((ref) async {
            calls++;
            if (calls == 1) throw StateError('boom');
            return <BudgetUsage>[];
          }),
        ],
      );
      expect(find.text('Could not read your budgets'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('No budgets yet'), findsOneWidget);
    });
  });

  group('New budget page', () {
    Future<void> enter(WidgetTester tester, String value) async {
      await tester.enterText(find.byType(TextField), value);
      await tester.tap(find.text('Save budget'));
      await tester.pumpAndSettle();
    }

    shellTest('the amount and Save sit just above the keyboard', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
        size: const Size(360, 780),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final field = tester.getRect(find.byType(TextField));
      final save = tester.getRect(find.text('Save budget'));
      final chips = tester.getRect(find.text('Overall'));
      expect(chips.bottom, lessThan(field.top));
      expect(field.bottom, lessThan(save.top));
      expect(save.bottom, lessThanOrEqualTo(780 - 300));
      expect(780 - 300 - save.bottom, lessThan(80));
      // The chips scroll under a lined bar; the back button scrolls with
      // them instead of pinning a second clip edge at the top.
      // The bar is a lit surface (#80) whose ring lines its top edge.
      final bar = tester.widget<FincyCard>(
        find.byKey(const ValueKey('budget-new-bar')),
      );
      expect(bar.flatBottom, isTrue);
      expect(
        find.ancestor(
          of: find.byType(BackButton),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
    });

    shellTest('blank, zero and too large amounts show an error', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
      );
      for (final bad in ['', '0', '99999999']) {
        await enter(tester, bad);
        expect(
          find.textContaining('Enter an amount above zero'),
          findsOneWidget,
          reason: bad,
        );
      }
      expect(await tester.runAsync(engine.budgets), isEmpty);
      await tester.enterText(find.byType(TextField), '5');
      await tester.pump();
      expect(find.textContaining('Enter an amount above zero'), findsNothing);
    });

    shellTest('saves an overall budget and returns to the tab', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      await _openNew(tester);
      await enter(tester, '1500.50');
      final saved = (await tester.runAsync(engine.budgets))!;
      expect(saved.single.category, isNull);
      expect(saved.single.monthlyLimit, const Paise(150050));
      expect(find.textContaining('left of'), findsOneWidget);
      expect(find.text('New budget'), findsNothing);
    });

    shellTest('a deep link leaves to the Budgets tab', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
      );
      await enter(tester, '100');
      expect(find.text('New budget'), findsNothing);
      expect(find.textContaining('left of'), findsOneWidget);
    });

    shellTest('Free: a category choice opens the paywall', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
      );
      expect(find.byIcon(Icons.lock_outline), findsWidgets);
      await tester.tap(find.text('Food'));
      // The paywall orb animates for ever: pump, do not settle.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('Premium: saves a category budget', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      expect(find.byIcon(Icons.lock_outline), findsNothing);
      await tester.tap(find.text('Food'));
      await tester.pump();
      await enter(tester, '2000');
      final saved = (await tester.runAsync(engine.budgets))!;
      expect(saved.single.category, 'food');
      expect(saved.single.monthlyLimit, const Paise(200000));
    });

    shellTest('a plan that lapses on the form does not save a category', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        overrides: [
          entitlementProvider.overrideWith((ref) => ref.watch(_planProvider)),
        ],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TextField)),
      );
      container.read(_planProvider.notifier).set(_premium);
      await tester.pump();
      await tester.tap(find.text('Food'));
      await tester.pump();
      container.read(_planProvider.notifier).set(Entitlement.free);
      await tester.pump();
      await tester.enterText(find.byType(TextField), '2000');
      await tester.tap(find.text('Save budget'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PaywallPage), findsOneWidget);
      expect(await tester.runAsync(engine.budgets), isEmpty);
    });

    shellTest('a lapsed Save never turns into the overall budget', (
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
        tester.element(find.byType(TextField)),
      );
      container.read(_planProvider.notifier).set(_premium);
      await tester.pump();
      await tester.tap(find.text('Food'));
      await tester.pump();
      container.read(_planProvider.notifier).set(Entitlement.free);
      await tester.pump();
      await tester.enterText(find.byType(TextField), '2000');
      // Save, go back from the paywall, Save again.
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Save budget'));
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(PaywallPage), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('premium-back')));
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
      }
      final saved = (await tester.runAsync(engine.budgets))!;
      expect(saved.single.category, isNull);
      expect(saved.single.monthlyLimit, const Paise(5000000));
    });

    shellTest('a choice that has a budget is titled as an edit', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(
        () => engine.setBudget(category: 'food', monthlyPaise: 5000),
      );
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      expect(find.text('New budget'), findsOneWidget);
      await tester.tap(find.text('Food'));
      await tester.pump();
      expect(find.text('Edit budget'), findsOneWidget);
      expect(find.text('New budget'), findsNothing);
    });

    shellTest('a budget used to the rupee offers no daily allowance', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        overrides: [
          budgetUsageProvider.overrideWith(
            (ref) async => const [
              BudgetUsage(
                category: null,
                limit: Paise(100000),
                spent: Paise(100000),
              ),
            ],
          ),
        ],
      );
      expect(find.text('left of ₹1,000'), findsOneWidget);
      expect(find.textContaining('a day for'), findsNothing);
    });

    shellTest('picking Overall again after a category works', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        overrides: [entitlementProvider.overrideWithValue(_premium)],
      );
      await tester.tap(find.text('Food'));
      await tester.pump();
      await tester.tap(find.text('Overall'));
      await tester.pump();
      await enter(tester, '300');
      final saved = (await tester.runAsync(engine.budgets))!;
      expect(saved.single.category, isNull);
    });

    shellTest('a failed save shows an error and stays', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        overrides: [
          saveBudgetProvider.overrideWithValue(
            ({category, required monthlyPaise}) async =>
                throw StateError('broken'),
          ),
        ],
      );
      await enter(tester, '100');
      expect(
        find.text('Could not save the budget. Try again.'),
        findsOneWidget,
      );
      expect(find.text('New budget'), findsOneWidget);
    });
  });

  group('Remove budget', () {
    Future<void> remove(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Remove budget'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
    }

    shellTest('the overall budget goes after a confirm', (tester) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 4000000));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.textContaining('left of')),
      );
      // Profile and Year view read this one.
      container.listen(overallBudgetProvider, (_, _) {});
      await _openNew(tester);
      await tester.tap(find.byTooltip('Remove budget'));
      await tester.pumpAndSettle();
      expect(find.text('Remove Overall budget?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await tester.runAsync(engine.budgets), hasLength(1));

      await remove(tester);
      expect(await tester.runAsync(engine.budgets), isEmpty);
      expect(find.text('No budgets yet'), findsOneWidget);
      expect(find.text('Budget removed'), findsOneWidget);
      expect(container.read(overallBudgetProvider).value, 0);
    });

    shellTest('Free can remove a category budget left from Premium', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() async {
        await engine.setBudget(monthlyPaise: 4000000);
        await engine.setBudget(category: 'food', monthlyPaise: 100000);
      });
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      await _openNew(tester);
      await tester.tap(find.text('Food'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsNothing);
      await remove(tester);
      final left = (await tester.runAsync(engine.budgets))!;
      expect(left.single.category, isNull);
      expect(find.text('Food'), findsNothing);
    });

    shellTest('is offered only for a choice that has a budget', (tester) async {
      final engine = await openEngine(tester);
      await tester.runAsync(
        () => engine.setBudget(category: 'food', monthlyPaise: 100000),
      );
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
      );
      expect(find.byTooltip('Remove budget'), findsNothing);
      await tester.tap(find.text('Food'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Remove budget'), findsOneWidget);
    });

    shellTest('a failed removal says so and stays', (tester) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 100000));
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
      await remove(tester);
      expect(
        find.text('Could not remove the budget. Try again.'),
        findsOneWidget,
      );
      expect(find.text('Edit budget'), findsOneWidget);
      expect(await tester.runAsync(engine.budgets), hasLength(1));
    });
  });

  group('edge cases', () {
    for (final path in ['/budgets', '/budget/new']) {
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
              });
              await pumpApp(
                tester,
                engine,
                initialLocation: path,
                dark: dark,
                textScale: scale,
                size: smallPhone,
              );
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  });
}
