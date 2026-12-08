import 'package:fincy/app/providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shell_harness.dart';

void main() {
  shellTest('Insights shows Your patterns, free, below the summary', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/insights',
      overrides: [
        patternsProvider.overrideWith(
          (ref) => Stream.value(const [
            PatternCandidate(
              id: 'recurring:1234567:0:1-2:rent',
              kind: PatternKind.recurring,
              rule: null,
              category: 'rent',
              status: PatternStatus.suggested,
              evidence: 4,
              facts: {'count': 4, 'minPaise': 1500000, 'maxPaise': 1500000},
            ),
          ]),
        ),
      ],
    );
    await tester.scrollUntilVisible(
      find.text('Your patterns'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Recurring payments'), findsOneWidget);
    expect(find.text('Needs your OK'), findsOneWidget);

    // Free: answering needs no Premium.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('pattern-yes')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const ValueKey('pattern-yes')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
