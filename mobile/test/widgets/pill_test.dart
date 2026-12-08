import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy/widgets/pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  testWidgets('shows its label and icon', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: FincyPill(label: 'Spent', icon: Icons.arrow_upward_rounded),
      ),
    );
    expect(find.text('Spent'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
  });

  testWidgets('works without an icon', (tester) async {
    await pumpFincy(tester, const Scaffold(body: FincyPill(label: 'Plain')));
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('a long label wraps at 320 dp and scale 2.0', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: Center(
          child: FincyPill(
            label: 'An extremely long pill label that needs more room',
            icon: Icons.info_outline,
          ),
        ),
      ),
      size: smallPhone,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the label is vertically centred at scale $scale', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        const Scaffold(
          body: Center(child: FincyPill(label: '+₹3,100 in')),
        ),
        textScale: scale,
      );
      final box = tester.getRect(find.byType(FincyCard));
      final text = tester.getRect(find.text('+₹3,100 in'));
      expect(
        ((text.top - box.top) - (box.bottom - text.bottom)).abs(),
        lessThanOrEqualTo(1),
      );
    });
  }
}
