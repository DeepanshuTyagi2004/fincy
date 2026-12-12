import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The Who step's Next.
Finder splitNextButton() => find.text('Next');

/// Who → How: taps Next.
Future<void> splitNext(WidgetTester tester) => _tap(tester, splitNextButton());

/// How → Details: taps Done with the plan as it is.
Future<void> splitHowDone(WidgetTester tester) =>
    _tap(tester, find.byKey(const ValueKey('split-how-done')));

/// Who → Details with the default plan: Next, then Done.
Future<void> splitToDetails(WidgetTester tester) async {
  await splitNext(tester);
  await splitHowDone(tester);
}

/// A step header name ("Who", "How", "Details").
Finder splitStep(String name) => find.byKey(ValueKey('split-step-$name'));
