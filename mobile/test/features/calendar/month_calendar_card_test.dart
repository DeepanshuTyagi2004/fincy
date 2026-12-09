import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/app/theme/habits_tokens.dart';
import 'package:fincy/features/calendar/month_calendar_card.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/pump_fincy.dart';

Paise _p(int rupees) => Paise(rupees * 100);

final _now = DateTime.utc(2026, 12, 9, 6);

Widget _card({
  bool masked = false,
  int year = 2026,
  int month = 12,
  Map<int, Paise>? spend,
  DateTime? now,
}) => Scaffold(
  body: SingleChildScrollView(
    child: AmountMask(
      masked: masked,
      child: MonthCalendarCard(
        year: year,
        month: month,
        spend: spend ?? {3: _p(420), 4: _p(1240), 9: _p(860)},
        now: now ?? _now,
      ),
    ),
  ),
);

BoxDecoration _dot(WidgetTester tester, int day) =>
    tester.widget<DecoratedBox>(find.byKey(ValueKey('cal-dot-$day'))).decoration
        as BoxDecoration;

double _x(WidgetTester tester, int day) =>
    tester.getCenter(find.byKey(ValueKey('cal-dot-$day'))).dx;

void main() {
  testWidgets('card shows month name, total and one dot per day', (
    tester,
  ) async {
    await pumpFincy(tester, _card());
    expect(find.text('December'), findsOneWidget);
    expect(find.text('₹2,520.00', findRichText: true), findsOneWidget);
    expect(find.byKey(const ValueKey('cal-dot-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('cal-dot-31')), findsOneWidget);
    expect(find.byKey(const ValueKey('cal-dot-32')), findsNothing);
    expect(find.byKey(const ValueKey('cal-dot-0')), findsNothing);
  });

  testWidgets('December 2026 starts on a Tuesday: five labelled weeks', (
    tester,
  ) async {
    await pumpFincy(tester, _card());
    for (final span in ['1–6', '7–13', '14–20', '21–27', '28–31']) {
      expect(find.text(span), findsOneWidget);
    }
    expect(find.text('M'), findsOneWidget);
    expect(find.text('T'), findsNWidgets(2));
    expect(find.text('W'), findsOneWidget);
    expect(find.text('F'), findsOneWidget);
    expect(find.text('S'), findsNWidgets(2));
    // Tuesday the 1st sits in the Tuesday column, under no Monday dot.
    expect(_x(tester, 1), closeTo(_x(tester, 8), .1));
    expect(_x(tester, 7), lessThan(_x(tester, 1)));
  });

  testWidgets('a month starting Monday has no leading gap', (tester) async {
    // June 2026: Monday the 1st, 30 days, five weeks.
    await pumpFincy(
      tester,
      _card(month: 6, spend: {1: _p(10)}, now: DateTime.utc(2026, 6, 2)),
    );
    for (final span in ['1–7', '8–14', '15–21', '22–28', '29–30']) {
      expect(find.text(span), findsOneWidget);
    }
    expect(_x(tester, 1), closeTo(_x(tester, 8), .1));
  });

  testWidgets('a 28-day February starting Sunday has a one-day first week', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _card(month: 2, spend: {1: _p(10)}, now: DateTime.utc(2026, 2, 10)),
    );
    for (final span in ['1', '2–8', '9–15', '16–22', '23–28']) {
      expect(find.text(span), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('cal-dot-28')), findsOneWidget);
    expect(find.byKey(const ValueKey('cal-dot-29')), findsNothing);
  });

  testWidgets('a 28-day February starting Monday fits four weeks', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _card(year: 2027, month: 2, spend: {}, now: DateTime.utc(2027, 2, 10)),
    );
    expect(find.text('1–7'), findsOneWidget);
    expect(find.text('22–28'), findsOneWidget);
    expect(find.text('29–35'), findsNothing);
  });

  testWidgets('dots are lit by spend, today ringed, days to come dimmed', (
    tester,
  ) async {
    await pumpFincy(tester, _card());
    final empty = _dot(tester, 5).color!;
    expect(_dot(tester, 4).color, isNot(empty));
    expect(_dot(tester, 9).border, isNotNull);
    expect(_dot(tester, 8).border, isNull);
    expect(_dot(tester, 10).border, isNull);
    // Day 10 is still to come: the same empty level, but fainter.
    expect(_dot(tester, 10).color!.a, lessThan(empty.a));
    expect(_dot(tester, 20).color!.a, lessThan(empty.a));
  });

  testWidgets('week totals, with a dash for weeks not started', (tester) async {
    await pumpFincy(tester, _card());
    expect(find.text('₹1,660', findRichText: true), findsOneWidget);
    expect(find.text('₹860', findRichText: true), findsOneWidget);
    expect(find.text('–'), findsNWidgets(3));
  });

  testWidgets('the busiest day is named in a pill', (tester) async {
    await pumpFincy(tester, _card());
    expect(
      find.text('Busiest day: Fri 4 Dec · ₹1,240', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('equal busiest days name the earlier one', (tester) async {
    await pumpFincy(tester, _card(spend: {9: _p(500), 4: _p(500)}));
    expect(
      find.text('Busiest day: Fri 4 Dec · ₹500', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('no pill when nothing was spent', (tester) async {
    await pumpFincy(tester, _card(spend: {}));
    expect(find.byKey(const ValueKey('cal-busiest')), findsNothing);
    expect(find.textContaining('Busiest'), findsNothing);
  });

  testWidgets('the card is one labelled button', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(tester, _card());
    expect(
      find.bySemanticsLabel(
        'December, ₹2,520.00 spent. Busiest day Fri 4 Dec, ₹1,240. '
        'Opens the calendar',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('with no spending the label has no busiest day', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(tester, _card(spend: {}));
    expect(
      find.bySemanticsLabel('December, ₹0.00 spent. Opens the calendar'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('hidden amounts leave every figure out', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(tester, _card(masked: true));
    expect(
      find.bySemanticsLabel('December. Opens the calendar'),
      findsOneWidget,
    );
    expect(find.text('Busiest day: Fri 4 Dec'), findsOneWidget);
    // The month total and the two weeks begun show the mask, no figure.
    expect(find.textContaining('••••', findRichText: true), findsNWidgets(3));
    expect(find.textContaining('1,', findRichText: true), findsNothing);
    handle.dispose();
  });

  testWidgets('card fits a narrow phone at large text', (tester) async {
    await pumpFincy(tester, _card(), size: const Size(320, 640), textScale: 2);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(390, 844), smallPhone]) {
    testWidgets('total ends at the content edge at ${size.width} dp', (
      tester,
    ) async {
      await pumpFincy(tester, _card(), size: size);
      final card = tester.getRect(find.byType(FincyCard).first);
      final total = tester.getTopRight(
        find.text('₹2,520.00', findRichText: true),
      );
      expect(total.dx, closeTo(card.right - FincyCard.inset.right, 1));
    });
  }

  testWidgets('day dots are the size of the habits heatmap dots', (
    tester,
  ) async {
    await pumpFincy(tester, _card());
    final size = tester.getSize(find.byKey(const ValueKey('cal-dot-9')));
    expect(size.width, HabitsTokens.heatDotMax - 2 * HabitsTokens.heatGap);
    expect(size.height, size.width);
  });

  testWidgets('the whole card opens the calendar on its month', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => _card()),
        GoRoute(
          path: '/calendar',
          builder: (_, state) => Text('calendar ${state.uri.query}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: FincyTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.tap(find.byType(MonthCalendarCard));
    await tester.pumpAndSettle();
    expect(find.text('calendar m=2026-12'), findsOneWidget);
  });
}
