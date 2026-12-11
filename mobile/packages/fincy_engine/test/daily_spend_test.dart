import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;
import 'package:test/test.dart';

import 'support.dart';

/// A UTC instant for an IST wall-clock time.
DateTime ist(int y, int mo, int d, [int h = 12, int mi = 0]) => DateTime.utc(
  y,
  mo,
  d,
  h,
  mi,
).subtract(const Duration(hours: 5, minutes: 30));

void main() {
  late FincyEngine engine;

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
  });
  tearDown(() => engine.close());

  Future<int> add(
    int rupees,
    DateTime at, {
    String direction = 'debit',
    String? ledgerClass,
  }) => engine.database
      .into(engine.database.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: rupees * 100,
          direction: direction,
          ledgerClass:
              ledgerClass ?? (direction == 'debit' ? 'spend' : 'income'),
          occurredAt: at,
          bank: 'HDFC',
          method: 'upi',
          counterparty: const Value('Cafe'),
        ),
      );

  final from = ist(2026, 12, 1, 0);
  final to = ist(2027, 1, 1, 0);

  test('daily spend sums spend by IST day', () async {
    await add(100, ist(2026, 12, 3, 23, 30));
    await add(50, ist(2026, 12, 3, 9));
    await add(200, ist(2026, 12, 4, 0, 30));
    await add(999, ist(2026, 12, 4), direction: 'credit');
    await add(500, ist(2026, 12, 5), ledgerClass: 'transfer');
    await add(700, ist(2027, 1, 1, 0, 1));
    final days = await engine.dailySpend(from, to);
    expect(days, {
      ist(2026, 12, 3, 0): const Paise(15000),
      ist(2026, 12, 4, 0): const Paise(20000),
    });
  });
}
