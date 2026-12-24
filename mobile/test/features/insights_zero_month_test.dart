import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/widgets/thread_meter.dart';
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

/// Audit #30: a month whose only payment counts as ₹0 (fully split, the
/// user's share nothing) made the pie's share 0/0.
void main() {
  shellTest('a month of ₹0 spending still lists and opens its payment', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await tester.runAsync(() => _addSplitAway(engine, 'food'));
    await pumpApp(
      tester,
      engine,
      initialLocation: '/insights/category?key=food',
    );
    expect(tester.takeException(), isNull);
    final see = find.byKey(const ValueKey('slice-see-payments'));
    await tester.scrollUntilVisible(
      see,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(see);
    // The list reads the ledger off the fake clock.
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TransactionRow), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  shellTest('a ₹0 category beside a real one draws an empty thread', (
    tester,
  ) async {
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
    final food = find.byKey(const ValueKey('slice-row-food'));
    await tester.scrollUntilVisible(
      food,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester
          .widget<ThreadMeter>(
            find.descendant(of: food, matching: find.byType(ThreadMeter)),
          )
          .value,
      0,
    );
    expect(tester.takeException(), isNull);
  });
}
