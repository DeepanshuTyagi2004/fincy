import 'package:fincy/app/providers.dart';
import 'package:fincy/features/calendar/calendar_providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/shell_harness.dart';

/// A UTC instant for an IST wall-clock time.
DateTime _ist(int y, int mo, int d, int h, int mi) => DateTime.utc(
  y,
  mo,
  d,
  h,
  mi,
).subtract(const Duration(hours: 5, minutes: 30));

void main() {
  late FincyEngine engine;
  late ProviderContainer container;

  setUp(() async {
    engine = await openMemoryEngine();
    container = ProviderContainer(
      overrides: [engineProvider.overrideWithValue(engine)],
    );
  });
  tearDown(() async {
    container.dispose();
    await engine.close();
  });

  Future<void> spend(int rupees, DateTime at) => engine.addManualExpense(
    amount: Paise(rupees * 100),
    occurredAt: at,
    label: 'Cafe',
  );

  test('monthSpendProvider sums spend by IST day of that month only', () async {
    await spend(10, _ist(2026, 11, 30, 23, 59));
    await spend(20, _ist(2026, 12, 3, 23, 30));
    await spend(5, _ist(2026, 12, 3, 9, 0));
    await spend(40, _ist(2026, 12, 4, 0, 30));
    await spend(80, _ist(2027, 1, 1, 0, 0));
    container
      ..listen(ledgerProvider, (_, _) {})
      ..listen(settledProvider, (_, _) {});
    await container.read(ledgerProvider.future);
    await container.read(settledProvider.future);
    final month = monthSpendProvider((year: 2026, month: 12));
    container.listen(month, (_, _) {});
    final days = await container.read(month.future);
    expect(days, {3: const Paise(2500), 4: const Paise(4000)});
  });

  test('a month with no spend is an empty map', () async {
    final month = monthSpendProvider((year: 2026, month: 2));
    // As a widget does: with no listener the provider is paused and never
    // hears the ledger settle.
    container.listen(month, (_, _) {});
    expect(await container.read(month.future), isEmpty);
  });
}
