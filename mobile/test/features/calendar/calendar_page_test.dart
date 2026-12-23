import 'dart:async';

import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/calendar/calendar_page.dart';
import 'package:fincy/features/calendar/calendar_providers.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/widgets/fincy_icon_button.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/pump_fincy.dart';

Paise _p(int rupees) => Paise(rupees * 100);

// Wed 9 Dec 2026, 11:30 IST.
final _now = DateTime.utc(2026, 12, 9, 6);

final _ledger = [
  entry(id: 1, paise: 42000, at: DateTime.utc(2026, 12, 3, 6)),
  entry(id: 2, paise: 8000, at: DateTime.utc(2026, 12, 3, 8)),
  entry(id: 3, paise: 86000, at: DateTime.utc(2026, 12, 9, 5)),
  entry(id: 4, paise: 15000, at: DateTime.utc(2026, 11, 20, 5)),
];

List<Override> _overrides({
  bool settled = true,
  Map<int, Map<int, Paise>>? months,
  Override? spend,
  List<LedgerEntry>? ledger,
}) => [
  nowProvider.overrideWithValue(_now),
  ambientMotionProvider.overrideWithValue(false),
  settledProvider.overrideWith((ref) => Stream.value(settled)),
  ledgerOf(ledger ?? _ledger),
  spend ??
      monthSpendProvider.overrideWith(
        (ref, m) async =>
            (months ??
                {
                  12: {3: _p(500), 9: _p(860)},
                  11: {20: _p(150)},
                })[m.month] ??
            const {},
      ),
];

Future<void> _pump(
  WidgetTester tester, {
  CalendarPage page = const CalendarPage(),
  List<Override>? overrides,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool still = false,
}) => pumpFincy(
  tester,
  ProviderScope(overrides: overrides ?? _overrides(), child: page),
  size: size,
  textScale: textScale,
  disableAnimations: still,
);

Finder _date(int day) => find.byKey(ValueKey('month-day-$day'));

FincyIconButton _arrow(WidgetTester tester, String tooltip) =>
    tester.widget<FincyIconButton>(
      find.widgetWithIcon(FincyIconButton, _icon[tooltip]!),
    );

const _icon = {
  'prev': Icons.chevron_left_rounded,
  'next': Icons.chevron_right_rounded,
};

void main() {
  group('free history', () {
    // 3 Sep 2026 is before the Free cutoff (1 Oct) on this clock.
    final old = entry(id: 9, paise: 77000, at: DateTime.utc(2026, 9, 3, 6));
    List<Override> plan(Entitlement e) => [
      ..._overrides(
        months: {
          9: {3: _p(770)},
        },
        ledger: [..._ledger, old],
      ),
      entitlementProvider.overrideWithValue(e),
    ];

    for (final e in [Entitlement.free, Entitlement.unconfirmedFree]) {
      testWidgets(
        'a month before the cutoff is locked (unconfirmed ${e.unconfirmed})',
        (tester) async {
          await _pump(
            tester,
            page: const CalendarPage(year: 2026, month: 9, day: 3),
            overrides: plan(e),
            still: true,
          );
          expect(find.text('September 2026'), findsOneWidget);
          expect(find.text('Older transactions'), findsOneWidget);
          expect(find.byType(TransactionRow), findsNothing);
          expect(find.text('₹770', findRichText: true), findsNothing);
        },
      );
    }

    testWidgets('the oldest free month still shows its amounts', (
      tester,
    ) async {
      await _pump(
        tester,
        page: const CalendarPage(year: 2026, month: 10),
        overrides: plan(Entitlement.free),
      );
      expect(find.text('Older transactions'), findsNothing);
    });

    testWidgets('Premium sees the older month', (tester) async {
      await _pump(
        tester,
        page: const CalendarPage(year: 2026, month: 9, day: 3),
        overrides: plan(const Entitlement(premium: true)),
      );
      expect(find.text('Older transactions'), findsNothing);
      expect(find.byType(TransactionRow), findsOneWidget);
      expect(find.text('₹770', findRichText: true), findsWidgets);
    });
  });

  testWidgets('opens on this month with today chosen', (tester) async {
    await _pump(tester);
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Wednesday, 9 December'), findsOneWidget);
    expect(find.byType(TransactionRow), findsOneWidget);
    expect(find.text('₹860', findRichText: true), findsWidgets);
  });

  testWidgets('tapping a day lists that day\'s transactions', (tester) async {
    await _pump(tester);
    await tester.tap(_date(3));
    await tester.pumpAndSettle();
    expect(find.text('Thursday, 3 December'), findsOneWidget);
    expect(find.byType(TransactionRow), findsNWidgets(2));
    expect(
      tester
          .widgetList<TransactionRow>(find.byType(TransactionRow))
          .map((r) => r.entry.id),
      [1, 2],
    );
  });

  testWidgets('empty day shows "No spending"', (tester) async {
    await _pump(tester);
    await tester.tap(_date(4));
    await tester.pumpAndSettle();
    expect(find.text('Friday, 4 December'), findsOneWidget);
    expect(find.text('No spending'), findsOneWidget);
    expect(find.byType(TransactionRow), findsNothing);
  });

  testWidgets('calendar page swipes to previous month', (tester) async {
    await _pump(tester);
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    // No day is chosen in a month that is not the current one.
    expect(find.byType(TransactionRow), findsNothing);
    await tester.tap(_date(20));
    await tester.pumpAndSettle();
    expect(find.text('Friday, 20 November'), findsOneWidget);
    expect(find.byType(TransactionRow), findsOneWidget);
    // Back to the current month: today is chosen again.
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Wednesday, 9 December'), findsOneWidget);
  });

  testWidgets('a leftward drag on a row pages the month, never splits', (
    tester,
  ) async {
    await _pump(tester);
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    await tester.tap(_date(20));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.byType(TransactionRow), findsOneWidget);
    await tester.ensureVisible(find.byType(TransactionRow));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(TransactionRow), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Split'), findsNothing);
  });

  testWidgets('the arrows change month and stop at the current one', (
    tester,
  ) async {
    await _pump(tester);
    expect(_arrow(tester, 'next').onPressed, isNull);
    expect(_arrow(tester, 'prev').onPressed, isNotNull);
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(_arrow(tester, 'next').onPressed, isNotNull);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
  });

  testWidgets('a new month can be reached without reopening', (tester) async {
    var now = _now;
    await pumpFincy(
      tester,
      ProviderScope(
        overrides: [
          ..._overrides().skip(1),
          nowProvider.overrideWith((ref) => now),
        ],
        child: const CalendarPage(),
      ),
    );
    expect(_arrow(tester, 'next').onPressed, isNull);
    now = DateTime.utc(2027, 1, 2, 6);
    ProviderScope.containerOf(
      tester.element(find.byType(CalendarPage)),
    ).invalidate(nowProvider);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('January 2027'), findsOneWidget);
  });

  testWidgets('the oldest month has no previous arrow', (tester) async {
    await _pump(tester, still: true);
    for (var i = 0; i < 120; i++) {
      _arrow(tester, 'prev').onPressed!();
      await tester.pumpAndSettle();
    }
    expect(_arrow(tester, 'prev').onPressed, isNull);
  });

  testWidgets('a link opens the month and day it names', (tester) async {
    await _pump(
      tester,
      page: const CalendarPage(year: 2026, month: 11, day: 20),
    );
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Friday, 20 November'), findsOneWidget);
    expect(find.byType(TransactionRow), findsOneWidget);
    expect(_arrow(tester, 'next').onPressed, isNotNull);
  });

  testWidgets('a link past the current month still opens it', (tester) async {
    await _pump(
      tester,
      page: const CalendarPage(year: 2027, month: 2, day: 10),
    );
    expect(find.text('February 2027'), findsOneWidget);
    expect(find.text('Wednesday, 10 February'), findsOneWidget);
    expect(find.text('This day is still to come'), findsOneWidget);
    expect(find.text('No spending'), findsNothing);
    expect(_arrow(tester, 'next').onPressed, isNull);
  });

  testWidgets('reads your messages until the ledger is settled', (
    tester,
  ) async {
    await _pump(tester, overrides: _overrides(settled: false));
    expect(find.text('Reading your messages'), findsOneWidget);
    expect(_date(3), findsNothing);
  });

  testWidgets('shows loading while the month is not known', (tester) async {
    await pumpFincy(
      tester,
      ProviderScope(
        overrides: _overrides(
          spend: monthSpendProvider.overrideWith(
            (ref, m) => Completer<Map<int, Paise>>().future,
          ),
        ),
        child: const CalendarPage(),
      ),
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Loading your transactions'), findsOneWidget);
    expect(_date(3), findsNothing);
  });

  testWidgets('a failed month offers a retry', (tester) async {
    var failing = true;
    await _pump(
      tester,
      overrides: _overrides(
        spend: monthSpendProvider.overrideWith((ref, m) {
          ref.watch(ledgerProvider);
          return failing
              ? Future<Map<int, Paise>>.error(StateError('boom'))
              : Future.value(const <int, Paise>{});
        }),
      ),
    );
    expect(find.text('Could not load your transactions'), findsOneWidget);
    failing = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load your transactions'), findsNothing);
    expect(_date(3), findsOneWidget);
  });

  testWidgets('calendar fits narrow large text', (tester) async {
    await _pump(tester, size: const Size(320, 640), textScale: 2);
    await tester.tap(_date(3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('uncategorised line', () {
    final line = find.byKey(const ValueKey('uncategorised-line'));
    QuestionPeriod month(int m) => (
      fromUtc: istDayStartUtc(2026, m, 1),
      toUtc: istDayStartUtc(2026, m + 1, 1),
    );
    // Records every period the line asked about; answers [count].
    List<Override> counted(List<QuestionPeriod> seen, {int count = 3}) => [
      ..._overrides(),
      uncategorisedCountProvider.overrideWith((ref, p) {
        seen.add(p);
        return AsyncData(count);
      }),
    ];

    testWidgets('shows for the month on show', (tester) async {
      final seen = <QuestionPeriod>[];
      await _pump(tester, overrides: counted(seen));
      expect(line, findsOneWidget);
      expect(
        find.textContaining('3 payments left to categorise in Dec 2026'),
        findsOneWidget,
      );
      expect(seen.last, month(12));
    });

    testWidgets('hides at 0', (tester) async {
      await _pump(tester, overrides: counted([], count: 0));
      expect(line, findsNothing);
    });

    testWidgets('follows a swipe and the arrows', (tester) async {
      final seen = <QuestionPeriod>[];
      await _pump(tester, overrides: counted(seen));
      await tester.drag(find.byType(PageView), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(seen.last, month(11));
      expect(
        find.textContaining('left to categorise in Nov 2026'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(seen.last, month(12));
    });

    testWidgets('none on a month locked for Free, shown for Premium', (
      tester,
    ) async {
      final seen = <QuestionPeriod>[];
      Future<void> open(Entitlement e) => _pump(
        tester,
        page: const CalendarPage(year: 2026, month: 9),
        overrides: [...counted(seen), entitlementProvider.overrideWithValue(e)],
        still: true,
      );
      await open(Entitlement.free);
      expect(find.text('Older transactions'), findsOneWidget);
      expect(line, findsNothing);
      expect(seen, isEmpty);
      await open(const Entitlement(premium: true));
      expect(line, findsOneWidget);
      expect(seen.last, month(9));
    });

    testWidgets('Free keeps the line on the oldest free month', (tester) async {
      final seen = <QuestionPeriod>[];
      await _pump(
        tester,
        page: const CalendarPage(year: 2026, month: 10),
        overrides: counted(seen),
        still: true,
      );
      expect(line, findsOneWidget);
      expect(seen.last, month(10));
    });
  });
}
