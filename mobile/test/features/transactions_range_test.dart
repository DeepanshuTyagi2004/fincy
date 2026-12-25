import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/shell_harness.dart';

// "Now" in pumpApp is 2026-12-09 11:30 IST.
final _december = [
  entry(id: 1, counterparty: 'Swiggy', paise: 48600, category: 'food'),
  entry(
    id: 2,
    counterparty: 'Uber',
    paise: 20000,
    category: 'transport',
    at: DateTime.utc(2026, 12, 2, 5),
  ),
  entry(
    id: 3,
    counterparty: 'Salary',
    direction: Direction.credit,
    paise: 5000000,
    at: DateTime.utc(2026, 12, 3, 5),
  ),
];

Future<void> _open(WidgetTester tester, List<LedgerEntry> ledger) async {
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    reducedMotion: true,
    initialLocation: '/transactions',
    size: const Size(390, 2000),
    overrides: [
      ledgerOf(ledger),
      entitlementProvider.overrideWithValue(const Entitlement(premium: true)),
    ],
  );
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _row(int id) => find.byKey(ValueKey('txn-row-$id'));

Finder _in(String key, String words) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.textContaining(words),
);

void main() {
  shellTest('a picked range narrows the list and opens the picker on it', (
    tester,
  ) async {
    await _open(tester, _december);
    await _tap(tester, 'transactions-dates');
    await _tap(tester, 'date-day-1');
    await _tap(tester, 'date-day-2');
    expect(_in('date-summary', 'spent · 1 payment'), findsOneWidget);
    await _tap(tester, 'date-done');
    expect(_row(2), findsOneWidget);
    expect(_row(1), findsNothing);
    // Again: the picker starts on the range in force.
    await _tap(tester, 'transactions-dates');
    expect(_in('date-summary', '₹200'), findsOneWidget);
    await _tap(tester, 'date-close');
    expect(_row(1), findsNothing);
  });

  shellTest('under Received the range totals what came in', (tester) async {
    await _open(tester, _december);
    await _tap(tester, 'transactions-direction-2');
    await _tap(tester, 'transactions-dates');
    await _tap(tester, 'date-day-1');
    await _tap(tester, 'date-day-5');
    expect(_in('date-summary', 'received · 1 payment'), findsOneWidget);
  });

  shellTest('dates picked from the filter sheet change its count', (
    tester,
  ) async {
    await _open(tester, _december);
    await _tap(tester, 'transactions-filter');
    expect(find.text('Show 3 payments'), findsOneWidget);
    await _tap(tester, 'filter-date-pick');
    await _tap(tester, 'date-day-1');
    await _tap(tester, 'date-day-2');
    await _tap(tester, 'date-done');
    expect(find.text('Show 1 payment'), findsOneWidget);
  });

  shellTest('nothing spent in a month with money in says who sent what', (
    tester,
  ) async {
    await _open(tester, [
      for (final (id, who) in [(1, 'Asha'), (2, 'Ravi')])
        entry(
          id: id,
          counterparty: who,
          direction: Direction.credit,
          paise: 10000,
        ),
    ]);
    await _tap(tester, 'transactions-filter');
    await _tap(tester, 'filter-date-thisMonth');
    await _tap(tester, 'filter-done');
    await _tap(tester, 'transactions-direction-1');
    expect(find.text('Nothing spent, but 2 received'), findsOneWidget);
    expect(
      find.textContaining('You received ₹200 this month.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Show those'));
    await tester.pumpAndSettle();
    expect(_row(1), findsOneWidget);
    expect(_row(2), findsOneWidget);
  });

  shellTest('nothing in the dates offers what is at another time', (
    tester,
  ) async {
    await _open(tester, _december);
    await _tap(tester, 'transactions-filter');
    await _tap(tester, 'filter-date-lastMonth');
    await _tap(tester, 'filter-done');
    expect(
      find.text('Nothing in these dates, but 3 at other times'),
      findsOneWidget,
    );
    await tester.tap(find.text('Show those'));
    await tester.pumpAndSettle();
    expect(_row(1), findsOneWidget);
    expect(find.byKey(const ValueKey('active-date')), findsNothing);
  });

  shellTest('the category and unsure chips take their filter off', (
    tester,
  ) async {
    await _open(tester, [
      ..._december,
      entry(id: 4, counterparty: 'Held', unsure: true),
    ]);
    await _tap(tester, 'transactions-filter');
    await _tap(tester, 'category-food');
    await _tap(tester, 'filter-done');
    expect(_row(2), findsNothing);
    await _tap(tester, 'active-category');
    expect(_row(2), findsOneWidget);

    await _tap(tester, 'transactions-filter');
    await _tap(tester, 'filter-unsure');
    await _tap(tester, 'filter-done');
    expect(_row(2), findsNothing);
    await _tap(tester, 'active-unsure');
    expect(_row(2), findsOneWidget);
  });

  for (final (preset, shown) in [
    ('any', [1, 2, 3]),
    ('thisMonth', [1, 2]),
    ('lastMonth', [3]),
  ]) {
    shellTest('the $preset preset replaces picked dates', (tester) async {
      await _open(tester, [
        entry(id: 1, paise: 48600),
        entry(id: 2, paise: 20000, at: DateTime.utc(2026, 12, 2, 5)),
        entry(id: 3, paise: 30000, at: DateTime.utc(2026, 11, 20, 5)),
      ]);
      await _tap(tester, 'transactions-dates');
      await _tap(tester, 'date-day-1');
      await _tap(tester, 'date-day-2');
      await _tap(tester, 'date-done');
      await _tap(tester, 'transactions-filter');
      await _tap(tester, 'filter-date-$preset');
      await _tap(tester, 'filter-done');
      expect([
        for (final id in [1, 2, 3])
          if (_row(id).evaluate().isNotEmpty) id,
      ], shown);
    });
  }

  shellTest('search finds the title a row with no payee shows', (tester) async {
    await _open(tester, [
      entry(id: 1),
      entry(
        id: 2,
        counterparty: null,
        ledgerClass: LedgerClass.transfer,
        transfer: TransferKind.cardBill,
      ),
    ]);
    await tester.enterText(find.byType(TextField), 'HDFC');
    await tester.pumpAndSettle();
    expect(_row(2), findsOneWidget);
    expect(_row(1), findsNothing);
  });
}
