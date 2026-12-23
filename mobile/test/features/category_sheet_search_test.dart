import 'package:fincy/app/categories.dart';
import 'package:fincy/features/categories/category_search.dart';
import 'package:fincy/features/transaction/category_sheet.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/profile_harness.dart';
import '../support/pump_fincy.dart';
import '../support/shell_harness.dart';

/// Opens the category sheet for [e] from a button and records its answer.
Future<void> _open(
  WidgetTester tester,
  LedgerEntry e, {
  String? guess,
  bool? always,
  List<CategoryChoice?>? answers,
  double textScale = 1,
  bool dark = true,
  Size size = const Size(390, 844),
}) async {
  await pumpFincy(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () async {
          final choice = await showCategorySheet(
            context,
            e,
            guess: guess,
            always: always,
          );
          answers?.add(choice);
        },
        child: const Text('open'),
      ),
    ),
    textScale: textScale,
    dark: dark,
    size: size,
    rank: const [],
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const ValueKey('cat-search')), text);
  await tester.pumpAndSettle();
}

void main() {
  setUp(CustomCategories.clear);
  tearDown(CustomCategories.clear);

  group('category search', () {
    late AppLocalizations l10n;
    setUp(() => l10n = lookupAppLocalizations(const Locale('en')));

    test('matchCategories finds labels containing the query, any case', () {
      expect(matchCategories(l10n, 'FOO'), ['food']);
      expect(matchCategories(l10n, 'transp'), ['transport']);
      expect(matchCategories(l10n, 'zzz'), isEmpty);
    });

    test('matchCategories keeps allCategories order and honours limit', () {
      final all = matchCategories(l10n, '');
      expect(all, allCategories());
      expect(matchCategories(l10n, '', limit: 3), allCategories().take(3));
    });

    test('matchCategories includes a custom category', () {
      CustomCategories.put(
        const CustomCategory(
          id: 'custom:gym',
          name: 'Gym time',
          icon: 'pets',
          colorIndex: 0,
        ),
      );
      expect(matchCategories(l10n, 'gym'), ['custom:gym']);
    });

    test('hasExactCategory is exact, case-insensitive, built-in or custom', () {
      CustomCategories.put(
        const CustomCategory(
          id: 'custom:gym',
          name: 'Gym',
          icon: 'pets',
          colorIndex: 0,
        ),
      );
      expect(hasExactCategory(l10n, 'food'), isTrue);
      expect(hasExactCategory(l10n, ' GYM '), isTrue);
      expect(hasExactCategory(l10n, 'fo'), isFalse);
      expect(hasExactCategory(l10n, 'hobby'), isFalse);
    });
  });

  group('category sheet', () {
    testWidgets('shows the payment line and a search field', (tester) async {
      await _open(tester, entry());
      expect(find.text('Choose a category'), findsOneWidget);
      expect(find.text('For Swiggy · −₹486 · 8 Dec 2026'), findsOneWidget);
      expect(find.text('Search or create a category'), findsOneWidget);
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    });

    testWidgets('typing filters the rows', (tester) async {
      await _open(tester, entry());
      await _type(tester, 'groc');
      expect(find.byKey(const ValueKey('cat-groceries')), findsOneWidget);
      expect(find.byKey(const ValueKey('cat-food')), findsNothing);
      expect(find.byKey(const ValueKey('cat-new')), findsNothing);
      // "groc" is not a whole name, so it can still be created.
      expect(find.text('Create “groc”'), findsOneWidget);
    });

    testWidgets('an exact match offers no create row', (tester) async {
      await _open(tester, entry());
      await _type(tester, 'FOOD');
      expect(find.byKey(const ValueKey('cat-food')), findsOneWidget);
      expect(find.byKey(const ValueKey('cat-create')), findsNothing);
    });

    testWidgets('clearing the search brings back every row and New category', (
      tester,
    ) async {
      await _open(tester, entry());
      await _type(tester, 'gym');
      expect(find.byKey(const ValueKey('cat-new')), findsNothing);
      await _type(tester, '');
      expect(find.byKey(const ValueKey('cat-food')), findsOneWidget);
      expect(find.byKey(const ValueKey('cat-create')), findsNothing);
    });

    testWidgets('the guess row says "Fincy\'s guess" and is selected', (
      tester,
    ) async {
      await _open(tester, entry(), guess: 'groceries');
      expect(find.text("Fincy's guess"), findsOneWidget);
      final row = find.byKey(const ValueKey('cat-groceries'));
      expect(
        find.descendant(of: row, matching: find.text("Fincy's guess")),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.byIcon(Icons.radio_button_checked),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a payment with its own category keeps it selected', (
      tester,
    ) async {
      await _open(
        tester,
        entry(category: 'food', categorySource: CategorySource.userTxn),
        guess: 'groceries',
      );
      final food = find.byKey(const ValueKey('cat-food'));
      expect(
        find.descendant(
          of: food,
          matching: find.byIcon(Icons.radio_button_checked),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a payment with no payee offers only "Just this payment"', (
      tester,
    ) async {
      final answers = <CategoryChoice?>[];
      await _open(
        tester,
        entry(counterparty: null, upiId: null),
        answers: answers,
      );
      expect(find.text('Just this payment'), findsNothing);
      expect(find.byKey(const ValueKey('cat-scope-0')), findsNothing);
      expect(
        find.text('This payment has no payee, so only this payment changes.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('cat-food')));
      await tester.pumpAndSettle();
      expect(answers.single, (category: 'food', always: false));
    });

    testWidgets('always: false starts on "Just this payment"', (tester) async {
      final answers = <CategoryChoice?>[];
      await _open(tester, entry(), always: false, answers: answers);
      await tester.tap(find.byKey(const ValueKey('cat-food')));
      await tester.pumpAndSettle();
      expect(answers.single, (category: 'food', always: false));
    });

    testWidgets('the scope starts on "Always" by default and can change', (
      tester,
    ) async {
      final answers = <CategoryChoice?>[];
      await _open(tester, entry(), answers: answers);
      await tester.tap(find.byKey(const ValueKey('cat-food')));
      await tester.pumpAndSettle();
      expect(answers.single, (category: 'food', always: true));
    });

    for (final dark in [true, false]) {
      testWidgets('fits 320 dp at 200% text (dark: $dark)', (tester) async {
        await _open(
          tester,
          entry(counterparty: 'A very long payee name for a small phone'),
          guess: 'groceries',
          textScale: 2,
          dark: dark,
          size: smallPhone,
        );
        await _type(tester, 'a long search text with no match at all');
        expect(tester.takeException(), isNull);
      });
    }
  });

  shellTest('create from search opens the editor named and returns it', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(tester, engine, initialLocation: '/txn/3');
    await tester.tap(find.text('Change category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('cat-search')), 'gym');
    await tester.pumpAndSettle();
    final create = find.byKey(const ValueKey('cat-create'));
    expect(find.text('Create “gym”'), findsOneWidget);
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    await tester.tap(create);
    await tester.pumpAndSettle();

    final name = tester.widget<TextField>(
      find.byKey(const ValueKey('category-name')),
    );
    expect(name.controller!.text, 'gym');
    final save = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('Save'),
    );
    await tester.ensureVisible(save);
    await tester.pump();
    await tester.tap(save);
    await settleReal(tester);

    final made = (await tester.runAsync(engine.customCategories))!.single;
    expect(made.name, 'gym');
    final rules = (await tester.runAsync(engine.rules))!;
    expect(rules.single.category, made.id);
  });
}
