import 'package:fincy/features/insights/category_breakdown.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shell_harness.dart';

final _at = DateTime.utc(2026, 12, 8, 6);

Future<void> _addSplitAway(FincyEngine engine, String label) async {
  final id = await engine.addManualExpense(
    amount: const Paise(100000),
    occurredAt: _at,
    label: label,
    category: label,
  );
  await engine.setSplitShare(id, splitId: label, myShare: const Paise(0));
}

Finder _inDetail(String text) => find.descendant(
  of: find.byKey(const ValueKey('pie-detail')),
  matching: find.text(text),
);

/// Audit #30: a month whose only payment counts as ₹0 (fully split, the
/// user's share nothing) made the pie's share 0/0.
void main() {
  shellTest('a month of ₹0 spending shows 0% and still opens its payment', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await tester.runAsync(() => _addSplitAway(engine, 'food'));
    await pumpApp(tester, engine, initialLocation: '/insights');
    expect(tester.takeException(), isNull);
    expect(find.byType(CategoryBreakdown), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(_inDetail('₹0'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('pie-see-payments')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pie-see-payments')));
    // The list reads the ledger off the fake clock.
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TransactionRow), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  shellTest('a ₹0 category beside a real one reads 0%, not 1%', (tester) async {
    final engine = await openEngine(tester);
    await tester.runAsync(() async {
      await _addSplitAway(engine, 'food');
      await engine.addManualExpense(
        amount: const Paise(5000),
        occurredAt: _at,
        label: 'Cab',
        category: 'travel',
      );
    });
    await pumpApp(tester, engine, initialLocation: '/insights');
    expect(tester.takeException(), isNull);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
  });
}
