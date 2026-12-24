import 'package:fincy/features/transaction/entry_display.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/shell_harness.dart';

Future<List<String>> _decisions(WidgetTester tester, FincyEngine engine) async {
  final rows = (await tester.runAsync(
    () => engine.database
        .customSelect('SELECT txn_id, kind, value FROM user_decisions')
        .get(),
  ))!;
  return [
    for (final r in rows)
      '${r.read<int>('txn_id')}:${r.read<String>('kind')}='
          '${r.read<String>('value')}',
  ];
}

void main() {
  final l10n = AppLocalizationsEn();

  group('EntryDisplay income category', () {
    LedgerEntry credit(String category, CategorySource source) => entry(
      direction: Direction.credit,
      category: category,
      categorySource: source,
    );

    test('a sorted credit shows its category, an unsorted one none', () {
      expect(credit('salary', CategorySource.keyword).incomeCategory, 'salary');
      expect(
        credit('other_income', CategorySource.none).incomeCategory,
        isNull,
      );
      expect(credit('other', CategorySource.none).incomeCategory, isNull);
      expect(
        credit('other_income', CategorySource.userTxn).incomeCategory,
        'other_income',
      );
      expect(entry(category: 'food').incomeCategory, isNull);
    });

    test('shownCategory is the spend or income category only', () {
      expect(entry(category: 'food').shownCategory, 'food');
      expect(credit('refund', CategorySource.userTxn).shownCategory, 'refund');
      expect(entry(ledgerClass: LedgerClass.transfer).shownCategory, isNull);
    });

    test('the row word is the income category, else the guess, else Other', () {
      expect(
        credit('interest', CategorySource.keyword).typeLabel(l10n),
        'Interest',
      );
      expect(
        entry(
          direction: Direction.credit,
          category: 'other_income',
          counterparty: 'ACME TECH SOLUTIONS PVT LTD',
        ).typeLabel(l10n),
        'Salary?',
      );
      expect(
        entry(
          direction: Direction.credit,
          category: 'other_income',
          counterparty: 'Ravi Kumar',
        ).typeLabel(l10n),
        'From friends & family?',
      );
      expect(
        entry(
          direction: Direction.credit,
          category: 'other_income',
          counterparty: null,
        ).typeLabel(l10n),
        'Other income',
      );
      expect(entry(category: 'food').typeLabel(l10n), 'Food');
    });

    test('incomeGuess is only for an unsorted received payment', () {
      final company = entry(
        direction: Direction.credit,
        category: 'other_income',
        counterparty: 'ACME TECH SOLUTIONS PVT LTD',
      );
      expect(company.incomeGuess, 'salary');
      expect(
        entry(
          direction: Direction.credit,
          category: 'other_income',
          counterparty: null,
        ).incomeGuess,
        isNull,
      );
      expect(credit('salary', CategorySource.userTxn).incomeGuess, isNull);
      expect(entry(counterparty: 'ACME PVT LTD').incomeGuess, isNull);
      // A held credit keeps its guess for the category sheet only.
      final held = entry(
        direction: Direction.credit,
        ledgerClass: LedgerClass.needsReview,
        counterparty: 'ACME TECH SOLUTIONS PVT LTD',
      );
      expect(held.incomeGuess, isNull);
      expect(held.creditGuess, 'salary');
    });

    test('why-line for credits', () {
      expect(
        credit('salary', CategorySource.keyword).whyCategory(l10n),
        "Sorted from the payment's wording",
      );
      expect(
        credit('salary', CategorySource.learned).whyCategory(l10n),
        'Like earlier payments you sorted as Salary',
      );
      expect(
        credit('salary', CategorySource.userTxn).whyCategory(l10n),
        isNull,
      );
    });
  });

  group('credit detail and sheet', () {
    shellTest('the sheet lists only income categories, guess first', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([
            entry(
              direction: Direction.credit,
              counterparty: 'ACME TECH SOLUTIONS PVT LTD',
              category: 'other_income',
            ),
          ]),
        ],
      );
      // No pill for an unsorted credit.
      expect(find.text('Other income'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('cat-salary')), findsOneWidget);
      expect(find.byKey(const ValueKey('cat-from_people')), findsOneWidget);
      expect(find.byKey(const ValueKey('cat-food')), findsNothing);
      expect(find.byKey(const ValueKey('cat-new')), findsNothing);
      expect(find.byKey(const ValueKey('cat-scope')), findsNothing);
      expect(find.text("Fincy's guess"), findsOneWidget);
      // The guess is the first tile.
      final guess = tester.getTopLeft(find.byKey(const ValueKey('cat-salary')));
      final next = tester.getTopLeft(find.byKey(const ValueKey('cat-refund')));
      expect(guess.dy < next.dy || guess.dx < next.dx, isTrue);
      expect(find.textContaining('pays you'), findsOneWidget);
      // A search never offers to create a category.
      await tester.enterText(find.byKey(const ValueKey('cat-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('cat-create')), findsNothing);
      expect(find.text('No category matches "zzz"'), findsOneWidget);
    });

    shellTest('one tap sets the income category and the pill shows it', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/4');
      expect(find.text('Salary'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cat-salary')));
      await tester.pumpAndSettle();
      expect(await _decisions(tester, engine), ['4:category=salary']);
      expect(await tester.runAsync(engine.rules), isEmpty);
      expect(find.text('Salary'), findsWidgets);
    });

    shellTest('a credit with no payee says nothing is remembered', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([entry(direction: Direction.credit, counterparty: null)]),
        ],
      );
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('cat-selected')), findsNothing);
      expect(find.textContaining('pays you'), findsNothing);
    });

    shellTest('a sorted credit shows the pill and why-line', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([
            entry(
              direction: Direction.credit,
              category: 'interest',
              categorySource: CategorySource.keyword,
            ),
          ]),
        ],
      );
      expect(find.text('Interest'), findsOneWidget);
      expect(find.text("Sorted from the payment's wording"), findsOneWidget);
    });
  });

  testWidgets('a categorised credit never becomes a question', (tester) async {
    final engine = (await tester.runAsync(openMemoryEngine))!;
    addTearDown(() => tester.runAsync(engine.close));
    await tester.runAsync(
      () => engine.ingest([
        fixtureSms('hdfc_upi_credit', receivedAt: DateTime.utc(2026, 12, 9)),
      ]),
    );
    final now = DateTime.utc(2026, 12, 9, 12);
    final questions = await tester.runAsync(
      () => engine.watchCategoryQuestions(now: () => now).first,
    );
    final today = await tester.runAsync(
      () => engine.watchTodayPayments(now: () => now).first,
    );
    expect(questions, isEmpty);
    expect(today!.where((p) => p.entry.direction == Direction.credit), isEmpty);
  });
}
