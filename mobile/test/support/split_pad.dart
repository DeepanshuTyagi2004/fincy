import 'package:fincy/widgets/amount_calc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _padTap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// Opens "Show more options" on the How step of a split of two, if closed.
Future<void> showWays(WidgetTester tester) async {
  final more = find.byKey(const ValueKey('split-how-more'));
  if (more.evaluate().isNotEmpty) await _padTap(tester, 'split-how-more');
}

/// Types [text] as [id]'s amount on the How step's pad, then closes the pad.
/// A leading `-` picks "less than a share" (adjust only).
Future<void> splitPadType(WidgetTester tester, String id, String text) async {
  // The pad opens by itself with a way that is typed in.
  final open = find.byKey(ValueKey('split-pad-person-$id')).evaluate();
  await _padTap(
    tester,
    open.isEmpty ? 'split-how-amount-$id' : 'split-pad-person-$id',
  );
  if (find.byKey(const ValueKey('split-pad-sign-1')).evaluate().isNotEmpty) {
    await _padTap(tester, 'split-pad-sign-${text.startsWith('-') ? 1 : 0}');
  }
  // A digit replaces what is there; a backspace clears it.
  await _padTap(tester, 'amount-key-1');
  await _padTap(tester, 'amount-key-${CalcKeys.backspace}');
  for (final c in text.replaceFirst('-', '').split('')) {
    await _padTap(tester, 'amount-key-$c');
  }
  while (find.byKey(const ValueKey('split-pad-next')).evaluate().isNotEmpty) {
    await _padTap(tester, 'split-pad-next');
  }
}

/// What [id]'s amount box says on the How step.
String splitAmountText(WidgetTester tester, String id) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(ValueKey('split-how-amount-$id')),
        matching: find.byType(Text),
      ),
    )
    .data!;
