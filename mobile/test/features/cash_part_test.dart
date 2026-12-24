import 'package:fincy/features/transaction/swipe_to_split.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

/// Lets the real database answer while the screen keeps pumping: a loading
/// state animates, so `pumpAndSettle` would never end.
Future<void> _load(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  /// A ₹500 payment with a ₹600 share of an ₹800 bill: its id and the id of
  /// the ₹100 cash part.
  Future<(int, int)> split(
    WidgetTester tester,
    FincyEngine engine, [
    String body =
        'Rs 500.00 debited from A/c XX1234 to BARBEQUE NATION. UPI '
        'Reference number 634511111111',
  ]) async => (await tester.runAsync(() async {
    await engine.ingest([
      IncomingSms(
        sender: 'AD-HDFCBK',
        body: RawText(body),
        receivedAt: DateTime.utc(2026, 12, 8, 6),
      ),
    ]);
    final paid = (await engine.watchLedger().first).single.id;
    await engine.setSplitShare(
      paid,
      splitId: 's1',
      myShare: const Paise(60000),
      splitAmount: const Paise(80000),
    );
    final all = await engine.watchLedger().first;
    return (paid, all.singleWhere((e) => e.cashPartOf == paid).id);
  }))!;

  shellTest('the cash part says what it is and opens its payment', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final (_, cash) = await split(tester, engine);
    await pumpApp(
      tester,
      engine,
      textScale: 2,
      size: smallPhone,
      initialLocation: '/txn/$cash',
      settle: false,
    );
    await _load(tester);
    final card = find.byKey(const ValueKey('txn-cash-part'));
    expect(card, findsOneWidget);
    expect(find.text('Cash part of a split'), findsWidgets);
    expect(find.text('Added by you'), findsNothing);
    expect(find.byType(SwipeToSplit), findsOneWidget);
    expect(
      tester.widget<SwipeToSplit>(find.byType(SwipeToSplit)).enabled,
      isFalse,
    );

    await tester.tap(find.byKey(const ValueKey('txn-more')));
    await _load(tester);
    expect(find.text('Change category'), findsWidgets);
    expect(find.text('Delete entry'), findsOneWidget);
    expect(find.text('Edit name and note'), findsNothing);
    expect(find.text('Split this payment'), findsNothing);
    expect(find.text('Mark as self-transfer'), findsNothing);
    Navigator.of(tester.element(find.text('Delete entry'))).pop();
    await _load(tester);

    expect(find.text('Split this'), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('txn-category')));
    await _load(tester);
    await tester.tap(find.byKey(const ValueKey('txn-category')));
    await _load(tester);
    expect(
      find.text('This also changes the split payment it is part of.'),
      findsOneWidget,
    );
    Navigator.of(tester.element(find.text('Groceries'))).pop();
    await _load(tester);

    await tester.ensureVisible(card);
    await _load(tester);
    await tester.tap(card);
    await _load(tester);
    // The payment itself: the bank's amount, with the share on it.
    expect(find.text('₹500', findRichText: true), findsOneWidget);
  });

  shellTest('with no payee to follow, the row says it is the cash part', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await split(tester, engine, 'Rs 500.00 debited from A/c XX1234.');
    await pumpApp(
      tester,
      engine,
      initialLocation: '/transactions',
      settle: false,
    );
    await _load(tester);
    expect(find.text('Cash part of a split'), findsOneWidget);
  });
}
