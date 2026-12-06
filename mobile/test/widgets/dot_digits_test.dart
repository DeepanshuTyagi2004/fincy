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
