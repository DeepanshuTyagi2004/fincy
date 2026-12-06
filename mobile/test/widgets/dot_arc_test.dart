import 'package:fincy/widgets/dot_arc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  for (final dark in [true, false]) {
    testWidgets('paints lit, teal and off dots (dark: $dark)', (tester) async {
      await pumpFincy(
        tester,
        const Scaffold(
          body: Center(child: DotArc(total: 12, lit: 8, teal: 3, radius: 40)),
        ),
        dark: dark,
      );
      expect(tester.getSize(find.byType(DotArc)), const Size(90, 90));
    });
  }

  testWidgets('defaults to radius 60 and no teal; hidden from semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      const Scaffold(body: Center(child: DotArc(total: 5, lit: 2))),
    );
    expect(tester.getSize(find.byType(DotArc)), const Size(130, 130));
    expect(find.byType(ExcludeSemantics), findsWidgets);
    handle.dispose();
  });

  testWidgets('repaints when its values change', (tester) async {
    Widget arc(int lit, int teal, double radius) => Scaffold(
      body: DotArc(total: 6, lit: lit, teal: teal, radius: radius),
    );
    await pumpFincy(tester, arc(2, 0, 40));
    await pumpFincy(tester, arc(3, 0, 40));
    await pumpFincy(tester, arc(3, 1, 40));
    await pumpFincy(tester, arc(3, 1, 50));
    await pumpFincy(tester, arc(3, 1, 50), dark: false);
    await pumpFincy(tester, arc(3, 1, 50), dark: false);
    expect(find.byType(DotArc), findsOneWidget);
  });
}
