import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/features/budgets/budget_providers.dart';
import 'package:fincy/widgets/fincy_chip.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/list_search_checks.dart';
import '../support/shell_harness.dart';

final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);

const _categories = [
  'food',
  'groceries',
  'transport',
  'shopping',
  'bills',
  'health',
  'entertainment',
  'travel',
];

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

Finder _chip(String label) => find.widgetWithText(FincyChip, label);

Future<void> _pump(
  WidgetTester tester,
  FincyEngine engine,
  String location, {
  List<Override> overrides = const [],
}) => pumpApp(
  tester,
  engine,
  initialLocation: location,
  reducedMotion: true,
  size: const Size(390, 2400),
  overrides: [_premium, ...overrides],
);

void main() {
  shellTest('a new budget searches every category, past "More"', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await _pump(tester, engine, '/budget/new');
    final more = find.byKey(const ValueKey('budget-more-categories'));
    expect(more, findsOneWidget);
    expect(_chip('Travel'), findsNothing);
    await searchList(tester, 'travel');
    expect(_chip('Travel'), findsOneWidget);
    expect(more, findsNothing);
    await searchList(tester, 'zzz');
    expect(find.byKey(const ValueKey('list-search-none')), findsOneWidget);
    // Still there to make the one that was not found.
    expect(find.byKey(const ValueKey('budget-new-category')), findsOneWidget);
    await searchList(tester, '');
    expect(more, findsOneWidget);
  });

  shellTest('with no budget yet, every category can be searched', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await _pump(
      tester,
      engine,
      '/budgets',
      overrides: [
        budgetSuggestionProvider.overrideWith(
          (ref) async =>
              const BudgetSuggestion(amount: Paise(4000000), months: 3),
        ),
      ],
    );
    expect(find.text('Travel'), findsNothing);
    await searchList(tester, 'travel');
    expect(find.text('Travel'), findsOneWidget);
    await searchList(tester, 'zzz');
    expect(find.byKey(const ValueKey('list-search-none')), findsOneWidget);
  });

  for (final count in [8, 2]) {
    shellTest('$count budgets: searched from 8 on', (tester) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() async {
        for (var i = 0; i < count; i++) {
          await engine.setBudget(
            category: _categories[i],
            monthlyPaise: (i + 1) * 100000,
          );
        }
      });
      await _pump(tester, engine, '/budgets');
      if (count < 8) {
        expect(find.byKey(const ValueKey('list-search')), findsNothing);
        return;
      }
      await expectSearches(
        tester,
        'travel 8000',
        kept: find.byKey(const ValueKey('budget-card-travel')),
        gone: find.byKey(const ValueKey('budget-card-food')),
      );
      expect(find.text('8 budgets'), findsOneWidget);
    });

    shellTest('$count payments under a budget: searched from 8 on', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 4000000));
      await _pump(
        tester,
        engine,
        '/budget/detail',
        overrides: [
          ledgerOf([
            for (var i = 0; i < count; i++)
              entry(
                id: i + 1,
                counterparty: _shops[i],
                ledgerClass: LedgerClass.spend,
                at: DateTime.utc(2026, 12, 5, 6),
              ),
          ]),
        ],
      );
      if (count < 8) {
        expect(find.byKey(const ValueKey('list-search')), findsNothing);
        return;
      }
      await expectSearches(
        tester,
        'bravo 486',
        kept: find.text('Bravo'),
        gone: find.text('Alpha'),
      );
    });
  }
}
