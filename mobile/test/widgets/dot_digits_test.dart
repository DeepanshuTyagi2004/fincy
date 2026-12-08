import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/dot_digits.dart';
import 'package:fincy/widgets/dot_matrix.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  testWidgets('draws the text in the 5x7 font with a label', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      const Scaffold(body: DotDigits('12,5')),
      disableAnimations: true,
    );
    expect(find.byType(DotMatrix), findsOneWidget);
    expect(find.bySemanticsLabel('12,5'), findsOneWidget);
    expect(isStill(tester), isTrue);
    handle.dispose();
  });

  testWidgets('a decimal point is narrow: 2.5 is two digits and 2 columns', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DotDigits('2.5', key: ValueKey('decimal')),
            DotDigits('25', key: ValueKey('whole')),
          ],
        ),
      ),
      disableAnimations: true,
    );
    Size paint(String key) => tester.getSize(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(CustomPaint),
      ),
    );
    // The point adds its own two dot columns plus one gap, not a full digit.
    expect(
      paint('decimal').width - paint('whole').width,
      3 * Sizes.dotDigitStep,
    );
  });

  testWidgets('passes colour and delay through', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: DotDigits(
          '7',
          on: Colors.black,
          delay: Duration(milliseconds: 240),
        ),
      ),
      disableAnimations: true,
    );
    final m = tester.widget<DotMatrix>(find.byType(DotMatrix));
    expect(m.on, Colors.black);
    expect(m.delay, const Duration(milliseconds: 240));
  });
}
