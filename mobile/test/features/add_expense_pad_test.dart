import 'package:fincy/widgets/amount_calc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shell_harness.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  shellTest('the pad in a sheet shows the sum and its total', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/add',
      textScale: 2,
      size: const Size(320, 568),
    );
    await tester.tap(_key('add-open-pad'));
    await tester.pumpAndSettle();
    Future<void> press(String key) async {
      final finder = find.descendant(
        of: _key('add-pad-sheet'),
        matching: _key(key),
      );
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await press('amount-key-7');
    await press('amount-pad-calc');
    await press('amount-key-${CalcKeys.add}');
    await press('amount-key-5');
    expect(
      find.descendant(
        of: _key('add-pad-sheet'),
        matching: find.textContaining('= ₹12'),
      ),
      findsOneWidget,
    );
  });

  shellTest('a total over the limit says so', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, initialLocation: '/add');
    Future<void> press(String key) async {
      await tester.tap(_key(key).hitTestable());
      await tester.pumpAndSettle();
    }

    for (var i = 0; i < 9; i++) {
      await press('amount-key-9');
    }
    await press('amount-pad-calc');
    await press('amount-key-${CalcKeys.add}');
    for (var i = 0; i < 9; i++) {
      await press('amount-key-9');
    }
    expect(find.textContaining('cannot be more than'), findsOneWidget);
  });
}
