import 'package:fincy/widgets/amount_calc.dart';
import 'package:fincy/widgets/amount_calculator.dart';
import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _done = find.byKey(const ValueKey('amount-done'));

/// Types [text] into the amount field with Fincy's own pad, in place of what
/// is there. An empty field opens the pad by itself; otherwise a tap does.
Future<void> typeAmount(WidgetTester tester, String text) async {
  if (_done.evaluate().isEmpty) {
    await tester.ensureVisible(find.byType(AmountField));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AmountField));
    await tester.pumpAndSettle();
  }
  Future<void> press(String key) async {
    final finder = find.byKey(ValueKey('amount-key-$key'));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  for (var i = 0; i < 10; i++) {
    await press(CalcKeys.backspace);
  }
  for (final c in text.split('')) {
    await press(c);
  }
  await tester.ensureVisible(_done);
  await tester.tap(_done);
  await tester.pumpAndSettle();
}

/// Puts the pad that opened by itself away, with nothing typed.
Future<void> closePad(WidgetTester tester) async {
  await tester.tapAt(const Offset(10, 10));
  await tester.pumpAndSettle();
}

/// Scrolls to [finder] and taps it. The pad that opened by itself over an
/// empty amount is put away first, unless [finder] is on it.
Future<void> tapPastPad(WidgetTester tester, Finder finder) async {
  final pad = find.ancestor(of: _done, matching: find.byType(FincyBottomSheet));
  if (pad.evaluate().isNotEmpty &&
      find.descendant(of: pad, matching: finder).evaluate().isEmpty) {
    await closePad(tester);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
