import 'package:fincy/features/calendar/calendar_page.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/insights/compare_page.dart';
import 'package:fincy/features/insights/patterns_page.dart';
import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shell_harness.dart';

const _tall = Size(390, 2000);

Future<void> _open(
  WidgetTester tester,
  String location, {
  bool messages = false,
}) async {
  final engine = await openEngine(
    tester,
    messages: messages ? sampleMessages : const [],
  );
  await pumpApp(
    tester,
    engine,
    size: _tall,
    reducedMotion: true,
    initialLocation: location,
  );
}

Future<void> _tap(WidgetTester tester, String words) async {
  await tester.tap(find.text(words));
  await tester.pumpAndSettle();
}

void main() {
  for (final (words, screen) in [
    ('Payments', TransactionsPage),
    ('Patterns', PatternsPage),
    ('Back to Home', HomePage),
  ]) {
    shellTest('empty Notifications: $words', (tester) async {
      await _open(tester, '/inbox');
      await _tap(tester, words);
      expect(find.byType(screen), findsOneWidget);
    });
  }

  shellTest('the calendar compares with the month before', (tester) async {
    await _open(tester, '/calendar', messages: true);
    await tester.tap(find.byKey(const ValueKey('calendar-compare')));
    await tester.pumpAndSettle();
    expect(find.byType(ComparePage), findsOneWidget);
  });

  shellTest('a past month offers no compare of other months', (tester) async {
    await _open(tester, Routes.calendarOf(2026, 11), messages: true);
    expect(find.byType(CalendarPage), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-compare')), findsNothing);
  });
}
