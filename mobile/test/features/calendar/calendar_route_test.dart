import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/calendar/calendar_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/shell_harness.dart';

final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);

void main() {
  test('calendarOf builds the month and day query', () {
    expect(Routes.calendarOf(2026, 12), '/calendar?m=2026-12');
    expect(Routes.calendarOf(2027, 2, day: 5), '/calendar?m=2027-02&d=05');
  });

  shellTest('/calendar?m=&d= opens that month and day', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(
      tester,
      engine,
      initialLocation: Routes.calendarOf(2026, 11, day: 20),
    );
    expect(find.byType(CalendarPage), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Friday, 20 November'), findsOneWidget);
  });

  for (final plan in [Entitlement.free, Entitlement.unconfirmedFree]) {
    shellTest(
      'a locked month opens the paywall (unconfirmed ${plan.unconfirmed})',
      (tester) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        await pumpApp(
          tester,
          engine,
          reducedMotion: true,
          initialLocation: Routes.calendarOf(2026, 9),
          overrides: [entitlementProvider.overrideWithValue(plan)],
        );
        expect(find.text('Older transactions'), findsOneWidget);
        await tester.tap(find.text('Unlock with Premium'));
        await tester.pumpAndSettle();
        expect(find.byType(PaywallPage), findsOneWidget);
      },
    );
  }

  for (final bad in [
    '/calendar',
    '/calendar?m=garbage',
    '/calendar?m=2026-13',
  ]) {
    shellTest('$bad falls back to the current month', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: bad);
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.text('Wednesday, 9 December'), findsOneWidget);
    });
  }

  shellTest('d=31 in February selects nothing', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/calendar?m=2026-02&d=31',
      overrides: [_premium],
    );
    expect(find.text('February 2026'), findsOneWidget);
    expect(find.textContaining('31 February'), findsNothing);
    expect(find.textContaining('March'), findsNothing);
  });

  shellTest('d=0 selects nothing', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/calendar?m=2026-02&d=0',
      overrides: [_premium],
    );
    expect(find.text('February 2026'), findsOneWidget);
    expect(find.textContaining('Sunday'), findsNothing);
    expect(find.textContaining(', 0 '), findsNothing);
  });

  shellTest('year 0000 falls back to the current month', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(tester, engine, initialLocation: '/calendar?m=0000-05');
    expect(find.text('December 2026'), findsOneWidget);
  });
}
