import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/categories.dart';
import 'package:fincy/widgets/fincy_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/list_search_checks.dart';
import '../support/profile_harness.dart';
import '../support/shell_harness.dart';

const _premium = Entitlement(premium: true);

/// Scrolls [finder] into view and taps it.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Types [name] in the open editor and saves it.
Future<void> _save(WidgetTester tester, String name) async {
  await tester.enterText(find.byKey(const ValueKey('category-name')), name);
  await tester.pump();
  final save = find.descendant(
    of: find.byType(BottomSheet),
    matching: find.text('Save category'),
  );
  await tester.ensureVisible(save);
  await tester.pump();
  await tester.tap(save);
  await settleReal(tester);
}

void main() {
  setUp(CustomCategories.clear);
  tearDown(CustomCategories.clear);

  shellTest('transaction detail: "New category" makes it and applies it', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(tester, engine, initialLocation: '/txn/3');
    await tester.tap(find.byKey(const ValueKey('txn-category')));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('cat-new')));
    await _save(tester, 'Hobby');

    final made = (await tester.runAsync(engine.customCategories))!.single;
    final rules = (await tester.runAsync(engine.rules))!;
    expect(rules.single.category, made.id);
    expect(find.textContaining('are now Hobby'), findsOneWidget);
    final entry = (await tester.runAsync(
      () => engine.watchLedger().first,
    ))!.firstWhere((e) => e.id == 3);
    expect(entry.category, made.id);
  });

  shellTest('transaction detail lists the user\'s categories', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    final made = (await tester.runAsync(
      () => engine.createCategory(name: 'Hobby', icon: 'pets', colorIndex: 2),
    ))!;
    await pumpApp(tester, engine, initialLocation: '/txn/3');
    await settleReal(tester);
    await tester.tap(find.byKey(const ValueKey('txn-category')));
    await tester.pumpAndSettle();
    // The user's own categories are a pill row under the search, not rows.
    expect(find.byKey(ValueKey('cat-${made.id}')), findsNothing);
    await tester.ensureVisible(find.byKey(ValueKey('cat-pill-${made.id}')));
    await tester.tap(find.byKey(ValueKey('cat-pill-${made.id}')));
    await tester.pumpAndSettle();
    expect((await tester.runAsync(engine.rules))!.single.category, made.id);
  });

  shellTest('add expense: "New category" chip selects the new category', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, initialLocation: '/add');
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('add-cat-new')),
      200,
      // The category strip; the subcategory chips scroll sideways under it.
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axis == Axis.horizontal,
          )
          .first,
    );
    await _tap(tester, find.byKey(const ValueKey('add-cat-new')));
    await _save(tester, 'Gym');
    final made = (await tester.runAsync(engine.customCategories))!.single;
    // The user's own categories come first in the row: scroll back to it.
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('add-cat-${made.id}')),
      -200,
      // The category strip; the subcategory chips scroll sideways under it.
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axis == Axis.horizontal,
          )
          .first,
    );
    expect(find.byKey(ValueKey('add-cat-${made.id}')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('amount-key-5')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('add-save')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    final entry = (await tester.runAsync(
      () => engine.watchLedger().first,
    ))!.single;
    expect(entry.category, made.id);
  });

  shellTest('new budget: Premium picks the new category at once', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/budget/new',
      overrides: [entitlementProvider.overrideWithValue(_premium)],
    );
    await _tap(tester, find.byKey(const ValueKey('budget-new-category')));
    await _save(tester, 'Gym');
    final made = (await tester.runAsync(engine.customCategories))!.single;
    expect(find.text('Gym'), findsOneWidget);
    expect(made.name, 'Gym');
    // Dismissed editor: nothing changes.
    await _tap(tester, find.byKey(const ValueKey('budget-new-category')));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect((await tester.runAsync(engine.customCategories))!, hasLength(1));
  });

  shellTest('new budget: a free plan only gets the category', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, initialLocation: '/budget/new');
    await _tap(tester, find.byKey(const ValueKey('budget-new-category')));
    await _save(tester, 'Gym');
    expect(find.text('Gym'), findsOneWidget);
    expect(find.textContaining('Premium'), findsWidgets);
    expect((await tester.runAsync(engine.customCategories))!, hasLength(1));
  });

  shellTest('rules: add one under a new category', (tester) async {
    final engine = await openEngine(tester);
    await ProfileRig(FakeApi()).pump(tester, engine, location: '/rules');
    await tester.enterText(find.byType(TextField), 'Vet');
    // The focused field scrolls itself into view first.
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('rule-category')));
    await _tap(tester, find.byKey(const ValueKey('cat-new')));
    await _save(tester, 'Hobby');
    await tapText(tester, 'Save rule');
    final made = (await tester.runAsync(engine.customCategories))!.single;
    expect((await tester.runAsync(engine.rules))!.single.category, made.id);
    expect(find.text('Hobby'), findsWidgets);
  });

  shellTest('rules: edit one into a new category', (tester) async {
    final engine = await openEngine(tester);
    await tester.runAsync(() => engine.upsertRule('vet', 'other'));
    await ProfileRig(FakeApi()).pump(tester, engine, location: '/rules');
    await tester.tap(find.byTooltip('Change category for vet'));
    await settleReal(tester);
    await _tap(tester, find.byKey(const ValueKey('cat-new')));
    await _save(tester, 'Hobby');
    final made = (await tester.runAsync(engine.customCategories))!.single;
    expect((await tester.runAsync(engine.rules))!.single.category, made.id);
  });

  shellTest('rules: a swipe down closes the edit sheet', (tester) async {
    final engine = await openEngine(tester);
    await tester.runAsync(() => engine.upsertRule('vet', 'other'));
    await ProfileRig(FakeApi()).pump(tester, engine, location: '/rules');
    await tester.tap(find.byTooltip('Change category for vet'));
    await settleReal(tester);
    expect(find.byKey(const ValueKey('cat-new')), findsOneWidget);
    await tester.drag(
      find.byKey(const ValueKey('sheet-grab')),
      const Offset(0, 600),
    );
    await settleReal(tester);
    expect(find.byKey(const ValueKey('cat-new')), findsNothing);
    expect((await tester.runAsync(engine.rules))!.single.category, 'other');
  });

  shellTest('Home, filters and compare list a custom category', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    final made = (await tester.runAsync(
      () => engine.createCategory(name: 'Hobby', icon: 'pets', colorIndex: 2),
    ))!;
    await tester.runAsync(() => engine.setCategory(3, made.id));
    await pumpApp(
      tester,
      engine,
      initialLocation: '/transactions',
      reducedMotion: true,
      size: const Size(390, 1600),
    );
    await settleReal(tester);
    await tester.tap(find.byKey(const ValueKey('transactions-filter')));
    await tester.pumpAndSettle();
    final pill = find.byKey(ValueKey('category-${made.id}'));
    await tester.ensureVisible(pill);
    await tester.tap(pill);
    await settleReal(tester);
    expect(tester.takeException(), isNull);
  });

  shellTest('add expense: the search chip finds a category', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, initialLocation: '/add', reducedMotion: true);
    await _tap(tester, find.byKey(const ValueKey('add-cat-search')));
    await tester.enterText(find.byKey(const ValueKey('cat-search')), 'heal');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cat-food')), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('cat-health')));
    expect(
      tester
          .widget<FincyChip>(find.byKey(const ValueKey('add-cat-health')))
          .selected,
      isTrue,
    );
  });

  shellTest('the transactions filter finds a category', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/transactions',
      reducedMotion: true,
    );
    await _tap(tester, find.byKey(const ValueKey('transactions-filter')));
    await expectSearches(
      tester,
      'shop',
      kept: find.byKey(const ValueKey('category-shopping')),
      gone: find.byKey(const ValueKey('category-food')),
    );
  });

  shellTest('rules: the edit sheet finds a category', (tester) async {
    final engine = await openEngine(tester);
    await tester.runAsync(() => engine.upsertRule('vet', 'other'));
    await ProfileRig(FakeApi()).pump(tester, engine, location: '/rules');
    await tester.tap(find.byTooltip('Change category for vet'));
    await settleReal(tester);
    await expectSearches(
      tester,
      'heal',
      kept: find.byKey(const ValueKey('rule-tile-health')),
      gone: find.byKey(const ValueKey('rule-tile-food')),
    );
  });
}
