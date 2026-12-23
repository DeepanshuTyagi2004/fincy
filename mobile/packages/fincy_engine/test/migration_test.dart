import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'support.dart';
import 'drift/fincy/generated/schema.dart';
import 'drift/fincy/generated/schema_v1.dart' as v1;
import 'drift/fincy/generated/schema_v2.dart' as v2;
import 'drift/fincy/generated/schema_v3.dart' as v3;
import 'drift/fincy/generated/schema_v4.dart' as v4;
import 'drift/fincy/generated/schema_v5.dart' as v5;
import 'drift/fincy/generated/schema_v6.dart' as v6;
import 'drift/fincy/generated/schema_v7.dart' as v7;
import 'drift/fincy/generated/schema_v8.dart' as v8;
import 'drift/fincy/generated/schema_v10.dart' as v10;
import 'drift/fincy/generated/schema_v11.dart' as v11;
import 'drift/fincy/generated/schema_v12.dart' as v12;
import 'drift/fincy/generated/schema_v13.dart' as v13;
import 'drift/fincy/generated/schema_v14.dart' as v14;
import 'drift/fincy/generated/schema_v15.dart' as v15;
import 'drift/fincy/generated/schema_v16.dart' as v16;
import 'drift/fincy/generated/schema_v9.dart' as v9;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('upgrades v1 to v2 keeping all rows', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.sourceEvents,
          v1.SourceEventsCompanion.insert(
            sender: 'AD-HDFCBK',
            fingerprint: 'fp1',
            receivedAt: 1700000000,
            outcome: 'parsed',
          ),
        );
        batch.insert(
          oldDb.transactions,
          v1.TransactionsCompanion.insert(
            amountPaise: 25000,
            direction: 'debit',
            ledgerClass: 'spend',
            occurredAt: 1700000000,
            bank: 'HDFC',
            method: 'upi',
          ),
        );
      },
      validateItems: (newDb) async {
        final events = await newDb.select(newDb.sourceEvents).get();
        final txns = await newDb.select(newDb.transactions).get();
        expect(events.single.fingerprint, 'fp1');
        expect(txns.single.amountPaise, 25000);
        expect(await newDb.select(newDb.cursors).get(), isEmpty);
      },
    );
  });

  test('upgrades v1 to v2 with a matching schema', () async {
    final schema = await verifier.schemaAt(1);
    final db = FincyDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 2);
    await db.close();
  });

  test('upgrades v2 to v3 keeping rows and adding empty tables', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.transactions,
          v2.TransactionsCompanion.insert(
            amountPaise: 25000,
            direction: 'debit',
            ledgerClass: 'spend',
            occurredAt: 1700000000,
            bank: 'HDFC',
            method: 'upi',
          ),
        );
      },
      validateItems: (newDb) async {
        expect(
          (await newDb.select(newDb.transactions).get()).single.bank,
          'HDFC',
        );
        expect(await newDb.select(newDb.budgets).get(), isEmpty);
        expect(await newDb.select(newDb.categoryRules).get(), isEmpty);
      },
    );
  });

  test('upgrades v3 to v4 keeping rows and adding the three tables', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 3,
      newVersion: 4,
      createOld: v3.DatabaseAtV3.new,
      createNew: v4.DatabaseAtV4.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.transactions,
          v3.TransactionsCompanion.insert(
            amountPaise: 25000,
            direction: 'debit',
            ledgerClass: 'spend',
            occurredAt: 1700000000,
            bank: 'HDFC',
            method: 'upi',
          ),
        );
      },
      validateItems: (newDb) async {
        expect(
          (await newDb.select(newDb.transactions).get()).single.bank,
          'HDFC',
        );
        expect(await newDb.select(newDb.txnClassification).get(), isEmpty);
        expect(await newDb.select(newDb.userDecisions).get(), isEmpty);
        expect(await newDb.select(newDb.patternCandidates).get(), isEmpty);
      },
    );
  });

  test('upgrades v4 to v5 keeping rows and adding scan_intents', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 4,
      newVersion: 5,
      createOld: v4.DatabaseAtV4.new,
      createNew: v5.DatabaseAtV5.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.transactions,
          v4.TransactionsCompanion.insert(
            amountPaise: 25000,
            direction: 'debit',
            ledgerClass: 'spend',
            occurredAt: 1700000000,
            bank: 'HDFC',
            method: 'upi',
          ),
        );
      },
      validateItems: (newDb) async {
        expect(
          (await newDb.select(newDb.transactions).get()).single.bank,
          'HDFC',
        );
        expect(await newDb.select(newDb.scanIntents).get(), isEmpty);
      },
    );
  });

  test('upgrades v5 to v6 keeping rows and adding tip_dismissals', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 5,
      newVersion: 6,
      createOld: v5.DatabaseAtV5.new,
      createNew: v6.DatabaseAtV6.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.transactions,
          v5.TransactionsCompanion.insert(
            amountPaise: 25000,
            direction: 'debit',
            ledgerClass: 'spend',
            occurredAt: 1700000000,
            bank: 'HDFC',
            method: 'upi',
          ),
        );
      },
      validateItems: (newDb) async {
        expect(
          (await newDb.select(newDb.transactions).get()).single.bank,
          'HDFC',
        );
        expect(await newDb.select(newDb.tipDismissals).get(), isEmpty);
      },
    );
  });

  test('upgrades v6 to v7 keeping rows; channel defaults to sms', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 6,
      newVersion: 7,
      createOld: v6.DatabaseAtV6.new,
      createNew: v7.DatabaseAtV7.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.sourceEvents,
          v6.SourceEventsCompanion.insert(
            sender: 'AD-HDFCBK',
            fingerprint: 'fp1',
            receivedAt: 1700000000,
            outcome: 'parsed',
          ),
        );
      },
      validateItems: (newDb) async {
        final event = (await newDb.select(newDb.sourceEvents).get()).single;
        expect(event.fingerprint, 'fp1');
        expect(event.channel, 'sms');
        expect(event.externalId, isNull);
        expect(await newDb.select(newDb.emailSenders).get(), isEmpty);
      },
    );
  });

  test('upgrades v7 to v8 keeping rows; groups start empty', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 7,
      newVersion: 8,
      createOld: v7.DatabaseAtV7.new,
      createNew: v8.DatabaseAtV8.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.txnClassification,
          v7.TxnClassificationData(
            txnId: 1,
            ledgerClass: 'spend',
            category: 'food',
            categorySource: 'merchant',
            unsure: 0,
          ),
        );
      },
      validateItems: (newDb) async {
        final row = (await newDb.select(newDb.txnClassification).get()).single;
        expect(row.category, 'food');
        expect(row.groupId, isNull);
        expect(row.groupRole, isNull);
        expect(row.effectiveAmountPaise, isNull);
        expect(row.effectiveDirection, isNull);
        expect(await newDb.select(newDb.txnGroups).get(), isEmpty);
        expect(await newDb.select(newDb.txnGroupMembers).get(), isEmpty);
      },
    );
  });

  test(
    'upgrades v8 to v9 keeping rows; custom categories start empty',
    () async {
      await verifier.testWithDataIntegrity(
        oldVersion: 8,
        newVersion: 9,
        createOld: v8.DatabaseAtV8.new,
        createNew: v9.DatabaseAtV9.new,
        openTestedDatabase: FincyDatabase.new,
        createItems: (batch, oldDb) {
          batch.insert(
            oldDb.budgets,
            v8.BudgetsData(category: 'food', monthlyPaise: 500000),
          );
        },
        validateItems: (newDb) async {
          final row = (await newDb.select(newDb.budgets).get()).single;
          expect(row.monthlyPaise, 500000);
          expect(await newDb.select(newDb.customCategories).get(), isEmpty);
        },
      );
    },
  );

  test('upgrades v9 to v10 keeping rows; seen emails start empty', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 9,
      newVersion: 10,
      createOld: v9.DatabaseAtV9.new,
      createNew: v10.DatabaseAtV10.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.budgets,
          v9.BudgetsData(category: 'food', monthlyPaise: 500000),
        );
      },
      validateItems: (newDb) async {
        final row = (await newDb.select(newDb.budgets).get()).single;
        expect(row.monthlyPaise, 500000);
        expect(await newDb.select(newDb.seenEmails).get(), isEmpty);
      },
    );
  });

  test(
    'upgrades v10 to v11 keeping rows; question snoozes start empty',
    () async {
      await verifier.testWithDataIntegrity(
        oldVersion: 10,
        newVersion: 11,
        createOld: v10.DatabaseAtV10.new,
        createNew: v11.DatabaseAtV11.new,
        openTestedDatabase: FincyDatabase.new,
        createItems: (batch, oldDb) {
          batch.insert(
            oldDb.budgets,
            v10.BudgetsData(category: 'food', monthlyPaise: 500000),
          );
        },
        validateItems: (newDb) async {
          final row = (await newDb.select(newDb.budgets).get()).single;
          expect(row.monthlyPaise, 500000);
          expect(await newDb.select(newDb.questionSnoozes).get(), isEmpty);
        },
      );
    },
  );

  test('v11 to v12 creates payment_prompts', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 11,
      newVersion: 12,
      createOld: v11.DatabaseAtV11.new,
      createNew: v12.DatabaseAtV12.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.budgets,
          v11.BudgetsData(category: 'food', monthlyPaise: 500000),
        );
      },
      validateItems: (newDb) async {
        final row = (await newDb.select(newDb.budgets).get()).single;
        expect(row.monthlyPaise, 500000);
        expect(await newDb.select(newDb.paymentPrompts).get(), isEmpty);
      },
    );
  });

  test('v12 to v13 adds credit_hint, empty for kept rows', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 12,
      newVersion: 13,
      createOld: v12.DatabaseAtV12.new,
      createNew: v13.DatabaseAtV13.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.transactions,
          v12.TransactionsCompanion.insert(
            amountPaise: 1200,
            direction: 'credit',
            ledgerClass: 'income',
            occurredAt: 1700000000,
            bank: 'HDFC',
            method: 'other',
          ),
        );
      },
      validateItems: (newDb) async {
        final row = (await newDb.select(newDb.transactions).get()).single;
        expect(row.amountPaise, 1200);
        expect(row.creditHint, isNull);
      },
    );
  });

  test('v13 to v14 adds balance_paise and balance_gap_dismissals', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 13,
      newVersion: 14,
      createOld: v13.DatabaseAtV13.new,
      createNew: v14.DatabaseAtV14.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.sourceEvents,
          v13.SourceEventsCompanion.insert(
            sender: 'AD-HDFCBK',
            fingerprint: 'f1',
            receivedAt: 1700000000,
            outcome: 'parsed',
          ),
        );
      },
      validateItems: (newDb) async {
        final kept = (await newDb.select(newDb.sourceEvents).get()).single;
        expect(kept.balancePaise, isNull);
        await newDb.customStatement(
          "INSERT INTO source_events (sender, fingerprint, received_at, "
          "outcome, balance_paise) VALUES ('AD-HDFCBK', 'f2', 1700000100, "
          "'parsed', 952000)",
        );
        await newDb.customStatement(
          "INSERT INTO balance_gap_dismissals (bank, account_last4, "
          "from_event_id, to_event_id) VALUES ('HDFC', '1234', 1, 2)",
        );
        expect(
          await newDb.select(newDb.balanceGapDismissals).get(),
          hasLength(1),
        );
        final rows = await newDb.select(newDb.sourceEvents).get();
        expect(rows.last.balancePaise, 952000);
      },
    );
  });

  test('v14 to v15 adds subcategories, keeping rules and choices', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 14,
      newVersion: 15,
      createOld: v14.DatabaseAtV14.new,
      createNew: v15.DatabaseAtV15.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.categoryRules,
          v14.CategoryRulesData(
            pattern: 'ramesh kumar',
            category: 'transport',
            source: 'you',
          ),
        );
        batch.insert(
          oldDb.userDecisions,
          v14.UserDecisionsData(
            txnId: 1,
            kind: 'category',
            value: 'food',
            decidedAt: 1700000000,
          ),
        );
        batch.insert(
          oldDb.txnClassification,
          v14.TxnClassificationCompanion.insert(
            txnId: const Value(1),
            ledgerClass: 'spend',
            category: 'food',
            categorySource: 'userTxn',
            unsure: 0,
          ),
        );
      },
      validateItems: (newDb) async {
        final rule = (await newDb.select(newDb.categoryRules).get()).single;
        expect((rule.category, rule.subcategory), ('transport', null));
        final choice = (await newDb.select(newDb.userDecisions).get()).single;
        expect((choice.value, choice.subcategory), ('food', null));
        final row = (await newDb.select(newDb.txnClassification).get()).single;
        expect((row.category, row.subcategory), ('food', null));
        expect(await newDb.select(newDb.customSubcategories).get(), isEmpty);
      },
    );
  });

  // Every start, so each table a later step alters is checked from before and
  // after the step that creates it.
  test('v15 to v16 adds custom budgets, keeping category ones', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 15,
      newVersion: 16,
      createOld: v15.DatabaseAtV15.new,
      createNew: v16.DatabaseAtV16.new,
      openTestedDatabase: FincyDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.budgets,
          v15.BudgetsCompanion.insert(category: 'food', monthlyPaise: 500000),
        );
      },
      validateItems: (newDb) async {
        final budget = (await newDb.select(newDb.budgets).get()).single;
        expect((budget.category, budget.monthlyPaise), ('food', 500000));
        expect(await newDb.select(newDb.customBudgets).get(), isEmpty);
      },
    );
  });

  test('upgrades every version to v16 with a matching schema', () async {
    for (var from = 1; from < 16; from++) {
      final schema = await verifier.schemaAt(from);
      final db = FincyDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 16);
      await db.close();
    }
  });

  test('wipe clears payment_prompts', () async {
    final engine = await openTestEngine();
    await engine.markNotified([1]);
    await engine.wipe();
    expect(
      await engine.database.select(engine.database.paymentPrompts).get(),
      isEmpty,
    );
    await engine.close();
  });

  group('cursors', () {
    late FincyDatabase db;
    setUp(() => db = FincyDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('cursor round-trips', () async {
      expect(await db.cursor('x'), isNull);
      await db.setCursor('x', 5);
      expect(await db.cursor('x'), 5);
      await db.setCursor('x', 9);
      expect(await db.cursor('x'), 9);
    });
  });
}
