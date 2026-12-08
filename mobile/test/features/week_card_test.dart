import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/features/home/week_card.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/contrast.dart';
import '../support/entries.dart';
import '../support/pump_fincy.dart';

Paise _p(int rupees) => Paise(rupees * 100);

/// Mon 420, Tue 1,240, Wed 380, Thu nothing, Fri (today) 860 so far.
WeekSpend _week({
  int today = 4,
  Paise? last,
  List<String> payees = const ['Swiggy', 'Blinkit'],
  List<int> days = const [420, 1240, 380, 0, 860, 0, 0],
}) => (
  perDay: [for (final d in days) _p(d)],
  todayIndex: today,
  lastWeekSoFar: last ?? _p(3537),
  peakPayees: payees,
);

Future<void> _pump(
  WidgetTester tester,
  WeekSpend week, {
  bool dark = true,
  bool masked = false,
  Size size = const Size(390, 844),
  double textScale = 1,
}) => pumpFincy(
  tester,
  Scaffold(
    body: SingleChildScrollView(
      child: AmountMask(
        masked: masked,
        child: WeekCard(week: week),
      ),
    ),
  ),
  dark: dark,
  size: size,
  textScale: textScale,
);

String _label(WidgetTester tester, int i) =>
    tester.widget<Text>(find.byKey(ValueKey('week-amount-$i'))).data!;

Color? _dot(WidgetTester tester, int day, int row) =>
    ((tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: find.byKey(ValueKey('week-dots-$day-$row')),
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration)
            as BoxDecoration)
        .color;

bool _glows(WidgetTester tester, int day, int row) =>
    ((tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: find.byKey(ValueKey('week-dots-$day-$row')),
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration)
            as BoxDecoration)
        .boxShadow !=
    null;

void main() {
  test('AmountMaskScope keeps its child (run-time construction)', () {
    // A tear-off builds it at run time, so coverage counts the constructor
    // the same way on every machine.
    const make = AmountMaskScope.new;
    const child = SizedBox();
    expect(make(child: child).child, same(child));
  });

  for (final dark in [true, false]) {
    final c = dark ? FincyColors.dark : FincyColors.light;
    group(dark ? 'dark' : 'light', () {
      testWidgets('title, total, chip, caption and amounts above the days', (
        tester,
      ) async {
        await _pump(tester, _week(), dark: dark);
        expect(find.text('This week'), findsOneWidget);
        expect(find.text('₹2,900', findRichText: true), findsOneWidget);
        expect(find.text('−18% vs last week'), findsOneWidget);
        expect(
          find.text('Tuesday was your biggest day · Swiggy and Blinkit'),
          findsOneWidget,
        );
        expect(
          [for (var i = 0; i < 7; i++) _label(tester, i)],
          ['₹420', '₹1.2k', '₹380', '₹0', '₹860', '', ''],
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('the chip and the biggest day read on the card', (
        tester,
      ) async {
        await _pump(tester, _week(), dark: dark);
        final chip = tester.widget<Text>(find.text('−18% vs last week'));
        final chipColour = chip.style!.color!;
        expect(chipColour, c.txn.received);
        expect(contrastRatio(chipColour, c.surface), greaterThanOrEqualTo(4.5));
        final label = tester.widget<Text>(
          find.byKey(const ValueKey('week-amount-1')),
        );
        expect(label.style!.color, c.accent);
        expect(contrastRatio(c.text2, c.surface), greaterThanOrEqualTo(4.5));
      });

      testWidgets('lit rows follow spend; the biggest day glows on top', (
        tester,
      ) async {
        await _pump(tester, _week(), dark: dark);
        // Tuesday fills all ten rows, in solid teal, glowing on the top row.
        expect(_dot(tester, 1, 9), c.accent);
        expect(_glows(tester, 1, 9), isTrue);
        expect(_glows(tester, 1, 8), isFalse);
        // Monday 420 of 1,240 lights 3 rows in the softer teal.
        final soft = c.accent.withValues(alpha: .7);
        expect(_dot(tester, 0, 2), soft);
        expect(_dot(tester, 0, 3), c.dmOff);
        // Thursday is empty, but a day with any spend lights one row.
        expect(_dot(tester, 3, 0), c.dmOff);
        expect(_dot(tester, 2, 2), soft);
        // Days to come are dimmer than empty days.
        expect(_dot(tester, 5, 0), c.dmOff.withValues(alpha: .5));
      });
    });
  }

  testWidgets('today has the filled day pill; future days are dimmed', (
    tester,
  ) async {
    await _pump(tester, _week());
    final c = FincyColors.dark;
    Color? pill(int i) =>
        ((tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: find.byKey(ValueKey('week-day-$i')),
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration)
                as BoxDecoration)
            .color;
    expect(pill(4), c.text, reason: 'Friday is today');
    for (final i in [0, 1, 2, 3, 5, 6]) {
      expect(pill(i), isNull);
    }
    for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) {
      expect(find.text(day), findsOneWidget);
    }
    Color? ink(String day) => tester.widget<Text>(find.text(day)).style!.color;
    expect(ink('Fri'), c.surface);
    expect(ink('Sat'), c.text3.withValues(alpha: .5));
    expect(ink('Thu'), c.text2);
  });

  testWidgets('the dashed line is labelled with the average so far', (
    tester,
  ) async {
    await _pump(tester, _week());
    // 2,900 over the five days from Monday to today.
    expect(find.text('avg ₹580'), findsOneWidget);
  });

  testWidgets('a quiet week: empty caption, no average line', (tester) async {
    await _pump(
      tester,
      _week(
        days: [0, 0, 0, 0, 0, 0, 0],
        payees: const [],
        last: const Paise(0),
      ),
    );
    expect(find.text('Nothing spent this week yet'), findsOneWidget);
    expect(find.textContaining('avg'), findsNothing);
    expect(find.textContaining('vs last week'), findsNothing);
    expect(_label(tester, 0), '₹0');
    expect(_dot(tester, 1, 9), FincyColors.dark.dmOff);
    expect(_glows(tester, 1, 9), isFalse);
  });

  testWidgets('the biggest day names one payee, two, or none', (tester) async {
    await _pump(tester, _week(payees: const ['Swiggy']));
    expect(find.text('Tuesday was your biggest day · Swiggy'), findsOneWidget);
    await _pump(tester, _week(payees: const []));
    expect(find.text('Tuesday was your biggest day'), findsOneWidget);
  });

  testWidgets('the chip says more, same, or nothing', (tester) async {
    await _pump(tester, _week(last: _p(2000)));
    expect(find.text('+45% vs last week'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('+45% vs last week')).style!.color,
      FincyColors.dark.txn.check,
    );
    await _pump(tester, _week(last: _p(2900)));
    expect(find.text('Same as last week'), findsOneWidget);
    await _pump(tester, _week(last: const Paise(0)));
    expect(find.textContaining('last week'), findsNothing);
  });

  testWidgets(
    'a day with the same spend as another keeps the first as biggest',
    (tester) async {
      await _pump(
        tester,
        _week(days: const [500, 500, 0, 0, 0, 0, 0], today: 1),
      );
      expect(
        find.textContaining('Monday was your biggest day'),
        findsOneWidget,
      );
    },
  );

  testWidgets('early in the week the days after today are unlabelled', (
    tester,
  ) async {
    await _pump(tester, _week(today: 0, days: const [420, 0, 0, 0, 0, 0, 0]));
    expect(_label(tester, 0), '₹420');
    for (var i = 1; i < 7; i++) {
      expect(_label(tester, i), '');
    }
    expect(find.text('avg ₹420'), findsOneWidget);
  });

  testWidgets('hidden amounts: no figures, only the mask', (tester) async {
    await _pump(tester, _week(), masked: true);
    expect(find.textContaining('₹', findRichText: true), findsWidgets);
    expect(find.text('₹2,900', findRichText: true), findsNothing);
    expect(find.text('avg $maskedAmount'), findsOneWidget);
    for (var i = 0; i < 7; i++) {
      expect(_label(tester, i), '');
    }
    expect(find.bySemanticsLabel('Amount hidden'), findsWidgets);
  });

  testWidgets('a screen reader hears each day so far', (tester) async {
    await _pump(tester, _week());
    expect(
      find.bySemanticsLabel(
        'Monday ₹420, Tuesday ₹1,240, Wednesday ₹380, Thursday nothing, '
        'Friday ₹860 so far',
      ),
      findsOneWidget,
    );
    await _pump(
      tester,
      _week(today: 1, days: const [0, 0, 0, 0, 0, 0, 0], payees: const []),
    );
    expect(
      find.bySemanticsLabel('Monday nothing, Tuesday nothing so far'),
      findsOneWidget,
    );
  });

  testWidgets('a 320 dp phone at 200% text does not overflow', (tester) async {
    await _pump(tester, _week(), size: smallPhone, textScale: 2);
    expect(tester.takeException(), isNull);
  });

  group('weekSpendProvider', () {
    // Wednesday 2026-12-09 11:30 IST.
    final now = DateTime.utc(2026, 12, 9, 6);

    ProviderContainer open(List<LedgerEntry> entries) {
      final container = ProviderContainer(
        overrides: [nowProvider.overrideWithValue(now), ledgerOf(entries)],
      );
      addTearDown(container.dispose);
      container.listen(ledgerProvider, (_, _) {});
      return container;
    }

    test(
      'compares with the same days last week and names the peak payees',
      () async {
        final container = open([
          // This week: Monday Swiggy 300 and Blinkit 120, Tuesday Swiggy 100,
          // Wednesday an unnamed 50.
          entry(id: 1, paise: 30000, at: DateTime.utc(2026, 12, 7, 5)),
          entry(
            id: 2,
            paise: 12000,
            counterparty: 'Blinkit',
            at: DateTime.utc(2026, 12, 7, 6),
          ),
          entry(id: 3, paise: 10000, at: DateTime.utc(2026, 12, 8, 5)),
          entry(id: 4, paise: 5000, counterparty: null, at: now),
          entry(
            id: 5,
            paise: 7000,
            merchantName: 'Zepto',
            counterparty: 'ZEPTO MARKETPLACE',
            at: DateTime.utc(2026, 12, 7, 7),
          ),
          // Last week: Monday 200 and Wednesday 100 count, Saturday does not.
          entry(id: 6, paise: 20000, at: DateTime.utc(2026, 11, 30, 5)),
          entry(id: 7, paise: 10000, at: DateTime.utc(2026, 12, 2, 5)),
          entry(id: 8, paise: 90000, at: DateTime.utc(2026, 12, 5, 5)),
          // Income is not spend.
          entry(
            id: 9,
            paise: 99900,
            direction: Direction.credit,
            at: DateTime.utc(2026, 12, 7, 5),
          ),
        ]);
        await container.read(ledgerProvider.future);
        final week = container.read(weekSpendProvider).requireValue;
        expect(week.todayIndex, 2);
        expect(week.perDay.map((p) => p.value), [
          49000,
          10000,
          5000,
          0,
          0,
          0,
          0,
        ]);
        expect(week.lastWeekSoFar.value, 30000);
        expect(week.peakPayees, ['Swiggy', 'Blinkit']);
      },
    );
  });
}
