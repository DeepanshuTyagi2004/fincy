import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:fincy/features/add/entry_details_form.dart';
import 'package:fincy/features/transaction/entry_display.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/shell_harness.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await _settle(tester);
}

Future<LedgerEntry> _entry(
  WidgetTester tester,
  FincyEngine engine,
  int id,
) async => (await tester.runAsync(
  () => engine.watchLedger().first,
))!.firstWhere((e) => e.id == id);

void main() {
  shellTest('Count as spending takes a transfer back', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await tester.runAsync(() => engine.setTransfer(3, isTransfer: true));
    await pumpApp(tester, engine, initialLocation: '/txn/3');
    await _settle(tester);
    await _tap(tester, 'txn-count-spend');
    expect((await _entry(tester, engine, 3)).isTransfer, isFalse);
  });

  shellTest('Count in totals leaves a payment out and back', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(tester, engine, initialLocation: '/txn/3');
    await _settle(tester);
    await _tap(tester, 'txn-count');
    expect((await _entry(tester, engine, 3)).excluded, isTrue);
  });

  shellTest('Add a note on a hand-added payment opens its details', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final id = (await tester.runAsync(
      () => engine.addManualExpense(
        amount: const Paise(48600),
        occurredAt: DateTime.utc(2026, 12, 8, 6),
        label: 'Food',
        category: 'food',
      ),
    ))!;
    await pumpApp(tester, engine, initialLocation: '/txn/$id');
    await _settle(tester);
    await _tap(tester, 'txn-add-note');
    expect(find.byType(EntryDetailsForm), findsOneWidget);
  });

  shellTest('a transfer from an account with no number names the bank', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/txn/1',
      overrides: [
        ledgerOf([
          entry(
            last4: null,
            ledgerClass: LedgerClass.transfer,
            transfer: TransferKind.ownName,
          ),
        ]),
      ],
    );
    expect(find.text('HDFC'), findsWidgets);
  });

  shellTest('more money received this month than shown can all be opened', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      size: const Size(390, 2400),
      initialLocation: '/txn/1',
      overrides: [
        ledgerOf([
          for (var id = 1; id <= 7; id++)
            entry(id: id, direction: Direction.credit),
        ]),
      ],
    );
    await tester.ensureVisible(find.text('View all'));
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    final page = tester.widget<TransactionsPage>(find.byType(TransactionsPage));
    expect(page.initial.direction, Direction.credit);
    expect(page.initial.from, DateTime.utc(2026, 12));
    expect(page.initial.to, DateTime.utc(2026, 12, 31));
  });
}
