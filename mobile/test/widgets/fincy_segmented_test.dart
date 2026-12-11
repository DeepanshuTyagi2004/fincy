import 'package:fincy/widgets/fincy_segmented.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  testWidgets('semanticLabels replace the visible labels for a reader', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      Scaffold(
        body: FincySegmented(
          labels: const ['%', '₹'],
          semanticLabels: const ['Percentages', 'Exact amounts'],
          selected: 0,
          onChanged: (_) {},
        ),
      ),
    );
    expect(find.bySemanticsLabel('Percentages'), findsOneWidget);
    expect(find.bySemanticsLabel('Exact amounts'), findsOneWidget);
    expect(find.bySemanticsLabel('%'), findsNothing);
    handle.dispose();
  });

  testWidgets('without semanticLabels the label is spoken', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      Scaffold(
        body: FincySegmented(
          labels: const ['A', 'B'],
          selected: 0,
          onChanged: (_) {},
        ),
      ),
    );
    expect(find.bySemanticsLabel('A'), findsOneWidget);
    handle.dispose();
  });
}
