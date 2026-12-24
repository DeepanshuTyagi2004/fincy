import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/profile_harness.dart' show settleReal;
import '../../support/shell_harness.dart';
import '../alerts/alerts_harness.dart' show alertsNow;

/// A payee that reads like a person's name: Fincy guesses a transfer but does
/// not sort it.
Future<FincyEngine> _open(WidgetTester tester, {int hour = 6}) async {
  final engine = await openEngine(
    tester,
    messages: [
      fixtureSms(
        'hdfc_upi_sent',
        receivedAt: DateTime.utc(2026, 12, 10, hour),
        rename: const {'SWIGGY': 'RAMESH KUMAR'},
      ),
    ],
  );
  await pumpApp(
    tester,
    engine,
    initialLocation: '/txn/1',
    reducedMotion: true,
    now: alertsNow,
  );
  await settleReal(tester);
  return engine;
}

void main() {
  shellTest('an unsorted payment shows the guess, Yes saves it for the payee', (
    tester,
  ) async {
    final engine = await _open(tester);
    expect(find.text('Personal transfer?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('txn-guess')));
    await settleReal(tester);
    final rule = (await tester.runAsync(engine.rules))!.single;
    expect(rule.category, 'personal_transfer');
    expect(find.byKey(const ValueKey('txn-guess')), findsNothing);
  });

  shellTest('Change opens the sheet with the same guess', (tester) async {
    await _open(tester);
    await tester.tap(find.byKey(const ValueKey('txn-category')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cat-guess')), findsOneWidget);
  });
}
