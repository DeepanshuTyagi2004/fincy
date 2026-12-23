import 'package:fincy/features/splits/settle_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Taps the widget with [key] on a settle-up step, scrolled into view.
Future<void> settleTap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Presses the keys of [sum] on the settle-up keypad, after clearing what is
/// there.
Future<void> settleType(WidgetTester tester, String sum) async {
  for (var i = 0; i < 9; i++) {
    await settleTap(tester, 'amount-key-⌫');
  }
  for (final key in sum.split('')) {
    await settleTap(tester, 'amount-key-$key');
  }
}

/// From wherever the form is, records the whole amount as cash.
Future<void> settleCash(WidgetTester tester) async {
  if (find.byKey(const ValueKey('settle-record')).evaluate().isEmpty) {
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-how-cash');
    await settleTap(tester, 'settle-next');
  }
  await settleTap(tester, 'settle-record');
}

/// The amount shown on the settle-up keypad step.
String settleAmount(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('amount-total'))).data!;

/// Backs out of the settle-up, a step at a time.
Future<void> settleClose(WidgetTester tester) async {
  while (find.byType(SettlePage).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('splits-back')));
    await tester.pumpAndSettle();
  }
}
