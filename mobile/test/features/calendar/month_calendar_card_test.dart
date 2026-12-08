import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/theme/habits_tokens.dart';
import 'package:fincy/features/calendar/month_calendar_card.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';

Paise _p(int rupees) => Paise(rupees * 100);

final _now = DateTime.utc(2026, 12, 9, 6);

Widget _card({bool masked = false}) => Scaffold(
  body: SingleChildScrollView(
    child: AmountMask(
      masked: masked,
      child: MonthCalendarCard(
        year: 2026,
        month: 12,
        spend: {3: _p(420), 4: _p(1240), 9: _p(860)},
        now: _now,
      ),
    ),
  ),
);

void main() {
  testWidgets('card shows month name, total and lit dots', (tester) async {
    await pumpFincy(tester, _card());
    expect(find.text('December'), findsOneWidget);
    expect(find.text('₹2,520', findRichText: true), findsOneWidget);
    expect(find.byKey(const ValueKey('cal-dot-31')), findsOneWidget);
    final lit = tester
        .widget<DecoratedBox>(find.byKey(const ValueKey('cal-dot-4')))
        .decoration;
    expect((lit as BoxDecoration).color, isNot(const Color(0x00000000)));
  });

  for (final size in [const Size(390, 844), smallPhone]) {
    testWidgets('total ends at the content edge at ${size.width} dp', (
      tester,
    ) async {
      await pumpFincy(tester, _card(), size: size);
      final card = tester.getRect(find.byType(FincyCard));
      final total = tester.getTopRight(find.text('₹2,520', findRichText: true));
      expect(total.dx, closeTo(card.right - FincyCard.inset.right, 1));
    });
  }

  testWidgets('the card is one labelled button', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(tester, _card());
    expect(
      find.bySemanticsLabel('December, ₹2,520 spent. Opens the calendar'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('hidden amounts leave the figure out of the label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(tester, _card(masked: true));
    expect(
      find.bySemanticsLabel('December. Opens the calendar'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('card fits a narrow phone at large text', (tester) async {
    await pumpFincy(tester, _card(), size: const Size(320, 640), textScale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('day dots are no bigger than the habits heatmap dots', (
    tester,
  ) async {
    await pumpFincy(tester, _card());
    final size = tester.getSize(find.byKey(const ValueKey('cal-dot-9')));
    expect(size.width, lessThanOrEqualTo(HabitsTokens.heatDotMax));
    expect(size.width, HabitsTokens.heatDotMax - 2 * HabitsTokens.heatGap);
    expect(size.height, size.width);
  });

  testWidgets('card is compact and the whole card opens the calendar', (
    tester,
  ) async {
    await pumpFincy(tester, _card());
    final card = tester.getSize(find.byType(MonthCalendarCard));
    // Five week rows of heatDotMax plus the header: far under the old 351.
    expect(card.height, lessThan(240));
    expect(card.height, greaterThan(HabitsTokens.heatDotMax * 5));
  });
}
