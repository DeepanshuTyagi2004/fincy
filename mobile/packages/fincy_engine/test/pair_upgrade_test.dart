import 'dart:io';

import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

/// A ledger paired before names were compared (#208) is corrected once on the
/// first read after the update.
void main() {
  final at = DateTime.utc(2026, 12, 5, 6);

  test('stored pairs are classified again on the first open', () async {
    final dir = Directory.systemTemp.createTempSync('fincy_pairs');
    addTearDown(() => dir.deleteSync(recursive: true));
    Future<FincyEngine> open() => FincyEngine.open(
      executor: NativeDatabase(File('${dir.path}/db')),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
      fullClassifyDelay: Duration.zero,
    );
    var engine = await open();
    await engine.addManualExpense(
      amount: const Paise(50000),
      occurredAt: at,
      label: 'PRIYA NAIR',
      bank: 'HDFC',
      accountLast4: '1111',
    );
    await engine.addManualIncome(
      amount: const Paise(50000),
      occurredAt: at,
      label: 'RAVI KUMAR',
      bank: 'SBI',
      accountLast4: '2222',
    );
    // As an older version stored them.
    await engine.database.customStatement(
      "UPDATE txn_classification SET ledger_class = 'transfer', "
      "transfer_kind = 'pair'",
    );
    await engine.database.customStatement(
      "DELETE FROM cursors WHERE name = 'pairNamesChecked'",
    );
    await engine.close();

    engine = await open();
    expect((await engine.monthSummary(2026, 12)).spend, const Paise(50000));
    expect(engine.classifyRuns, 1);
    await engine.close();

    // Once only, even with a real pair stored.
    engine = await open();
    await engine.monthSummary(2026, 12);
    expect(engine.classifyRuns, 0);
    await engine.close();
  });
}
