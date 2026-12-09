import 'package:drift/drift.dart' show Value;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/pipeline/classify_all.dart'
    show decisionLooksRight;
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late FincyEngine engine;
  late FincyDatabase db;

  setUp(() async {
    engine = await openTestEngine();
    db = engine.database;
  });
  tearDown(() => engine.close());

  Future<int> addSpend(String payee) => db
      .into(db.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: 30000,
          direction: Direction.debit.name,
          ledgerClass: LedgerClass.spend.name,
          occurredAt: DateTime.utc(2026, 12, 5, 6),
          bank: 'HDFC',
          counterparty: Value(payee),
          method: PaymentMethod.upi.name,
        ),
      );

  Future<LedgerEntry> entry(int id) async =>
      (await engine.watchLedger().first).firstWhere((e) => e.id == id);

  test('snoozeQuestion stores and overwrites the time', () async {
    final old = DateTime.utc(2020);
    await db
        .into(db.questionSnoozes)
        .insert(QuestionSnoozesCompanion.insert(key: 'a@upi', snoozedAt: old));
    await engine.snoozeQuestion('a@upi');
    await engine.snoozeQuestion('txn:7');
    final rows = await db.select(db.questionSnoozes).get();
    expect(rows.map((r) => r.key).toSet(), {'a@upi', 'txn:7'});
    final a = rows.firstWhere((r) => r.key == 'a@upi');
    expect(a.snoozedAt.isAfter(old), isTrue);
  });

  test('clearCategory removes only that payment category and '
      'reclassifies to source none', () async {
    final a = await addSpend('Kiran Store');
    final b = await addSpend('Other Shop');
    await engine.setCategory(a, 'groceries');
    await engine.setCategory(b, 'shopping');
    await engine.confirmLooksRight(a);
    expect((await entry(a)).categorySource, CategorySource.userTxn);

    await engine.clearCategory(a);

    expect((await entry(a)).categorySource, CategorySource.none);
    expect((await entry(b)).category, 'shopping');
    final kinds = (await db.select(db.userDecisions).get())
        .where((d) => d.txnId == a)
        .map((d) => d.kind);
    expect(kinds, [decisionLooksRight]);
  });

  test('wipe clears question_snoozes', () async {
    await engine.snoozeQuestion('a@upi');
    await engine.wipe();
    expect(await db.select(db.questionSnoozes).get(), isEmpty);
  });
}
