import 'package:fincy/app/providers.dart';
import 'package:fincy/features/budgets/budget_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shell_harness.dart';

void main() {
  // 2026-12-31 23:59 IST is 18:29 UTC (December); 18:30 UTC is 1 January IST.
  test('budgetUsage reads the IST month at the month boundary', () async {
    final engine = await openMemoryEngine();
    addTearDown(engine.close);
    await engine.ingest([
      fixtureSms(
        'hdfc_upi_sent',
        receivedAt: DateTime.utc(2026, 12, 31, 18, 29),
      ),
      fixtureSms(
        'sbi_upi_debit',
        receivedAt: DateTime.utc(2026, 12, 31, 18, 30),
      ),
    ]);
    await engine.setBudget(monthlyPaise: 100000000);

    Future<int> spentAt(DateTime now) async {
      final c = ProviderContainer(
        overrides: [
          engineProvider.overrideWithValue(engine),
          nowProvider.overrideWithValue(now),
        ],
      );
      addTearDown(c.dispose);
      // Listened, like a screen: a provider nobody listens to is paused, and
      // its wait for the settled ledger would never end.
      c.listen(budgetUsageProvider, (_, _) {});
      final usage = await c.read(budgetUsageProvider.future);
      return usage.single.spent.value;
    }

    final december = await spentAt(DateTime.utc(2026, 12, 31, 18, 29));
    final january = await spentAt(DateTime.utc(2026, 12, 31, 18, 30));
    expect(december, greaterThan(0));
    expect(january, greaterThan(0));
    // Each month sees only its own payment.
    expect(december, isNot(january));
    final all = await engine.watchLedger().first;
    expect(all.fold<int>(0, (s, e) => s + e.amount.value), december + january);
  });
}
