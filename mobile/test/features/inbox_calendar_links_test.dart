import 'package:fincy/features/calendar/calendar_page.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/insights/compare_page.dart';
import 'package:fincy/features/insights/patterns_page.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/shell_harness.dart';

const _tall = Size(390, 2000);

Future<void> _open(
  WidgetTester tester,
  String location, {
  bool messages = false,
  bool premium = false,
  DateTime? since,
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
    overrides: [
      if (since != null) ledgerOf([entry(at: since)]),
      if (premium)
        entitlementProvider.overrideWithValue(const Entitlement(premium: true)),
    ],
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

  shellTest('a past month compares itself with the month before it', (
    tester,
  ) async {
    await _open(
      tester,
      Routes.calendarOf(2026, 11),
      since: DateTime.utc(2026, 10, 5),
      premium: true,
    );
    expect(find.text('Compare with October'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('calendar-compare')));
    await tester.pumpAndSettle();
    expect(find.byType(ComparePage), findsOneWidget);
    expect(find.text('Any two months'), findsOneWidget);
  });

  shellTest('the first month has nothing before it to compare with', (
    tester,
  ) async {
    await _open(
      tester,
      Routes.calendarOf(2026, 10),
      since: DateTime.utc(2026, 10, 5),
      premium: true,
    );
    expect(find.byType(CalendarPage), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-compare')), findsNothing);
  });

  shellTest('on Free, comparing a past month opens the paywall', (
    tester,
  ) async {
    await _open(
      tester,
      Routes.calendarOf(2026, 11),
      since: DateTime.utc(2026, 10, 5),
    );
    expect(find.byType(CalendarPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('calendar-compare')));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsOneWidget);
  });
}
