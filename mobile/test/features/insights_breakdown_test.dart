import '../support/pump_fincy.dart' show pumpFincy;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy/features/insights/category_page.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/insights/breakdown.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';

LedgerEntry _spend(int id, int paise, String category, {DateTime? at}) =>
    LedgerEntry(
      id: id,
      amount: Paise(paise),
      direction: Direction.debit,
      ledgerClass: LedgerClass.spend,
      occurredAt: at ?? DateTime.utc(2026, 12, 8, 6),
      bank: 'HDFC',
      method: PaymentMethod.upi,
      category: category,
    );

void main() {
  test('sums a category, ties by name, and folds the tail into Other', () {
    final slices = breakdown(
      [
        _spend(1, 300, 'food'),
        _spend(2, 200, 'food'),
        // Tied at 400: ordered by name.
        _spend(3, 400, 'rent'),
        _spend(4, 400, 'fuel'),
        _spend(5, 300, 'travel'),
        _spend(6, 200, 'shopping'),
        _spend(7, 100, 'utilities'),
        _spend(8, 50, 'subscriptions'),
        // Another month: left out.
        LedgerEntry(
          id: 9,
          amount: const Paise(999),
          direction: Direction.debit,
          ledgerClass: LedgerClass.spend,
          occurredAt: DateTime.utc(2026, 11, 8),
          bank: 'HDFC',
          method: PaymentMethod.upi,
          category: 'food',
        ),
      ],
      year: 2026,
      month: 12,
      spent: true,
      nowUtc: DateTime.utc(2026, 12, 15),
    );
    expect(slices.map((s) => s.key), [
      'food',
      'fuel',
      'rent',
      'travel',
      'shopping',
      '',
    ]);
    expect(slices.first.amount, const Paise(500));
    // Utilities and subscriptions: the five largest keep their slices.
    expect(slices.last.isOther, isTrue);
    expect(slices.last.amount, const Paise(150));
  });

  test('each slice carries last month, Other the same set of keys', () {
    final nov = DateTime.utc(2026, 11, 10);
    final slices = breakdown(
      [
        for (final (i, c) in [
          'food',
          'fuel',
          'rent',
          'travel',
          'shopping',
          'utilities',
        ].indexed)
          _spend(i, 1000 - i * 100, c),
        _spend(10, 50, 'other'),
        _spend(11, 700, 'food', at: nov),
        _spend(12, 30, 'utilities', at: nov),
        _spend(13, 20, 'other', at: nov),
        // In last month, but not in the five largest this month: not Other's.
        _spend(14, 999, 'groceries', at: nov),
      ],
      year: 2026,
      month: 12,
      spent: true,
      nowUtc: DateTime.utc(2026, 12, 15),
    );
    expect(slices.first.key, 'food');
    expect(slices.first.previous, const Paise(700));
    expect(slices[1].previous, const Paise(0));
    expect(slices.last.isOther, isTrue);
    // Utilities (500) and uncategorised (50) now; 30 + 20 last month.
    expect(slices.last.amount, const Paise(550));
    expect(slices.last.previous, const Paise(50));
  });

  test('January compares with December of the year before', () {
    final slices = breakdown(
      [
        _spend(1, 400, 'food', at: DateTime.utc(2027, 1, 5)),
        _spend(2, 300, 'food', at: DateTime.utc(2026, 12, 5)),
      ],
      year: 2027,
      month: 1,
      spent: true,
      nowUtc: DateTime.utc(2027, 1, 20),
    );
    expect(slices.single.previous, const Paise(300));
  });

  test('an empty month has no slices, even with last month spent', () {
    expect(
      breakdown(
        [_spend(1, 300, 'food', at: DateTime.utc(2026, 11, 5))],
        year: 2026,
        month: 12,
        spent: true,
        nowUtc: DateTime.utc(2026, 12, 15),
      ),
      isEmpty,
    );
  });

  test('last month counts only the same days, as Compare does', () {
    final slices = breakdown(
      [
        _spend(1, 400, 'food', at: DateTime.utc(2026, 12, 5)),
        _spend(2, 100, 'food', at: DateTime.utc(2026, 11, 10)),
        // After day 15 of November: not "the same days".
        _spend(3, 900, 'food', at: DateTime.utc(2026, 11, 20)),
      ],
      year: 2026,
      month: 12,
      spent: true,
      nowUtc: DateTime.utc(2026, 12, 15),
    );
    expect(slices.single.previous, const Paise(100));
  });

  test('a slice splits by subcategory, largest first and Not set last', () {
    final slices = breakdown(
      [
        entry(id: 1, paise: 40000, category: 'transport', subcategory: 'auto'),
        entry(id: 2, paise: 90000, category: 'transport', subcategory: 'cab'),
        entry(id: 3, paise: 92000, category: 'transport'),
        entry(
          id: 4,
          paise: 3,
          category: 'transport',
          subcategory: 'custom:gone',
        ),
        entry(id: 5, paise: 100, category: 'food'),
      ],
      year: 2026,
      month: 12,
      spent: true,
      nowUtc: DateTime.utc(2026, 12, 15),
    );
    expect(slices.first.subcategories, [
      (key: 'cab', amount: const Paise(90000)),
      (key: 'auto', amount: const Paise(40000)),
      (key: null, amount: const Paise(92003)),
    ]);
    // Nothing has a subcategory: no split.
    expect(slices.last.subcategories, isEmpty);
  });

  Future<void> places(WidgetTester tester, List<LedgerEntry> entries) =>
      pumpFincy(
        tester,
        ProviderScope(
          overrides: [
            ledgerOf(entries),
            nowProvider.overrideWithValue(DateTime.utc(2026, 12, 9, 6)),
          ],
          child: Material(
            child: SingleChildScrollView(
              child: CategoryPayments(
                entries: entries,
                categories: const {'food'},
                range: (
                  fromUtc: DateTime.utc(2026, 11, 30, 18, 30),
                  toUtc: DateTime.utc(2026, 12, 31, 18, 30),
                ),
              ),
            ),
          ),
        ),
      );

  List<ListRow> placeRows(WidgetTester tester) => tester
      .widgetList<ListRow>(
        find.byWidgetPredicate(
          (w) => w is ListRow && '${w.key}'.contains('place-'),
        ),
      )
      .toList();

  testWidgets('payments with no payee open as one unnamed place', (
    tester,
  ) async {
    await places(tester, [
      entry(id: 1, counterparty: null, category: 'food', bank: 'HDFC'),
      entry(id: 2, counterparty: null, category: 'food', bank: 'SBI'),
    ]);
    await tester.pumpAndSettle();
    final row = placeRows(tester).single;
    expect(row.title, 'Unnamed payments');
    expect(row.onTap, isNotNull);
  });

  testWidgets('a cash part is not another payment to a place', (tester) async {
    await places(tester, [
      entry(id: 1, paise: 50000, category: 'food'),
      entry(id: 2, paise: 10000, category: 'food', cashPartOf: 1),
      // Its payment sits under another category: it still counts here.
      entry(
        id: 3,
        paise: 7000,
        category: 'food',
        counterparty: 'Chai',
        cashPartOf: 9,
      ),
    ]);
    await tester.pumpAndSettle();
    expect(placeRows(tester).map((r) => r.subtitle), [
      '1 payment',
      '1 payment',
    ]);
  });
}
