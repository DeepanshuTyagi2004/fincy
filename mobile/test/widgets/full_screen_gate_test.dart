import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/full_screen_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  for (final dark in [true, false]) {
    testWidgets('fills the screen on the bg token (dark: $dark)', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        const Scaffold(body: FullScreenGate(child: Text('Hold on'))),
        dark: dark,
      );
      expect(tester.getSize(find.byType(FullScreenGate)), const Size(390, 844));
      final page = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(FullScreenGate),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(page.color, (dark ? FincyColors.dark : FincyColors.light).bg);
      // No glow: nothing in the gate draws a gradient.
      expect(
        find.descendant(
          of: find.byType(FullScreenGate),
          matching: find.byType(DecoratedBox),
        ),
        findsNothing,
      );
    });
  }

  testWidgets('keeps content below the notch and above the home bar', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: FullScreenGate(
          child: Align(
            alignment: Alignment.topCenter,
            child: Text('Top', textDirection: TextDirection.ltr),
          ),
        ),
      ),
      padding: notch,
    );
    expect(tester.getTopLeft(find.text('Top')).dy, greaterThanOrEqualTo(59));
  });
}
