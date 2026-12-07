import 'package:fincy/features/insights/breakdown.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

LedgerEntry _spend(int id, int paise, String category) => LedgerEntry(
  id: id,
  amount: Paise(paise),
  direction: Direction.debit,
  ledgerClass: LedgerClass.spend,
  occurredAt: DateTime.utc(2026, 12, 8, 6),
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
}
