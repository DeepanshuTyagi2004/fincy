import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/features/calendar/month_grid.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';

Paise _p(int rupees) => Paise(rupees * 100);

// Wed 9 Dec 2026, 11:30 IST.
final _today = DateTime.utc(2026, 12, 9, 6);

Widget _grid({
  int year = 2026,
  int month = 12,
  Map<int, Paise> spend = const {},
  bool detailed = false,
  bool masked = false,
  int? selected,
  ValueChanged<int>? onTap,
  DateTime? today,
}) => Scaffold(
  body: SingleChildScrollView(
    child: AmountMask(
      masked: masked,
      child: MonthGrid(
        year: year,
        month: month,
        spend: spend,
        today: (today ?? _today).add(const Duration(hours: 5, minutes: 30)),
        detailed: detailed,
        selectedDay: selected,
        onDayTap: onTap,
      ),
    ),
  ),
);

Finder _dot(int day) => find.byKey(ValueKey('cal-dot-$day'));

BoxDecoration _decoration(WidgetTester tester, int day) =>
    tester.widget<DecoratedBox>(_dot(day)).decoration as BoxDecoration;

void main() {
  testWidgets('every day of the month gets one dot, Monday first', (
    tester,
  ) async {
    await pumpFincy(tester, _grid());
    for (var d = 1; d <= 31; d++) {
      expect(_dot(d), findsOneWidget, reason: 'day $d');
    }
    expect(_dot(32), findsNothing);
    // 1 Dec 2026 is a Tuesday: it sits under the Tue label.
    expect(
      tester.getCenter(_dot(1)).dx,
      closeTo(tester.getCenter(find.text('Tue')).dx, 0.5),
    );
    for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) {
      expect(find.text(day), findsOneWidget);
    }
  });

  testWidgets('February 2027 starts on Monday and fills four rows', (
    tester,
  ) async {
    await pumpFincy(tester, _grid(year: 2027, month: 2, detailed: true));
    expect(_dot(28), findsOneWidget);
    expect(_dot(29), findsNothing);
    expect(
      tester.getCenter(_dot(1)).dx,
      closeTo(tester.getCenter(find.text('Mon')).dx, 0.5),
    );
    expect(tester.getCenter(_dot(1)).dy, tester.getCenter(_dot(7)).dy);
    expect(
      tester.getCenter(_dot(22)).dy,
      greaterThan(tester.getCenter(_dot(15)).dy),
    );
    expect(tester.getCenter(_dot(22)).dy, tester.getCenter(_dot(28)).dy);
  });

  testWidgets('a six-week month renders every row', (tester) async {
    // 1 Aug 2026 is a Saturday, so the 31st (a Monday) is in a sixth row.
    await pumpFincy(
      tester,
      _grid(month: 8, today: DateTime.utc(2026, 8, 31, 6), detailed: true),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getCenter(_dot(31)).dy,
      greaterThan(tester.getCenter(_dot(24)).dy),
    );
    expect(
      tester.getCenter(_dot(31)).dx,
      closeTo(tester.getCenter(_dot(3)).dx, 0.5),
    );
  });

  testWidgets('dots are lit in five levels by share of the busiest day', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _grid(spend: {3: _p(100), 4: _p(1000), 5: _p(600)}),
    );
    final colors = FincyColors.dark;
    expect(_decoration(tester, 4).color, colors.accent);
    expect(_decoration(tester, 3).color, colors.accent.withValues(alpha: .22));
    expect(_decoration(tester, 5).color, colors.accent.withValues(alpha: .75));
    expect(_decoration(tester, 2).color, colors.dmOff);
  });

  testWidgets('today is ringed and future days dim', (tester) async {
    await pumpFincy(tester, _grid(spend: {9: _p(500), 20: _p(500)}));
    expect(_decoration(tester, 9).border, isNotNull);
    expect(_decoration(tester, 8).border, isNull);
    expect(_decoration(tester, 20).border, isNull);
    final past = _decoration(tester, 8).color!;
    final future = _decoration(tester, 10).color!;
    expect(future.a, lessThan(past.a));
  });

  testWidgets('a detailed cell shows the date, a dot and a compact amount', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _grid(
        detailed: true,
        spend: {3: _p(420), 4: Paise(124000), 5: _p(150000)},
      ),
    );
    String amount(int d) =>
        tester.widget<Text>(find.byKey(ValueKey('cal-amount-$d'))).data!;
    expect(find.byKey(const ValueKey('cal-date-3')), findsOneWidget);
    expect(amount(3), '₹420');
    expect(amount(4), '₹1.2k');
    expect(amount(5), '₹1.5L');
    expect(amount(6), '');
  });

  testWidgets(
    'the chosen day has a soft accent fill and tapping a day reports it',
    (tester) async {
      int? tapped;
      await pumpFincy(
        tester,
        _grid(detailed: true, selected: 3, onTap: (d) => tapped = d),
      );
      expect(
        find.descendant(
          of: find.byType(MonthGrid),
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).borderRadius != null &&
                (w.decoration as BoxDecoration).border == null &&
                (w.decoration as BoxDecoration).color ==
                    FincyColors.dark.accentSoft,
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('cal-date-12')));
      expect(tapped, 12);
    },
  );

  testWidgets('a day with no handler ignores taps', (tester) async {
    await pumpFincy(tester, _grid(detailed: true));
    await tester.tap(find.byKey(const ValueKey('cal-date-12')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('hidden amounts show no figure, spoken or drawn', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      _grid(detailed: true, masked: true, spend: {3: _p(420)}),
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('cal-amount-3'))).data,
      '',
    );
    expect(find.bySemanticsLabel('Thursday, 3 December'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('₹')), findsNothing);
    handle.dispose();
  });

  testWidgets('days are spoken with what was spent', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(tester, _grid(detailed: true, spend: {3: _p(420)}));
    expect(
      find.bySemanticsLabel('Thursday, 3 December, ₹420 spent'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Friday, 4 December, no spending'),
      findsOneWidget,
    );
    // A day still to come is only named.
    expect(find.bySemanticsLabel('Thursday, 31 December'), findsOneWidget);
    handle.dispose();
  });

  for (final detailed in [false, true]) {
    testWidgets('calendar fits narrow large text (detailed: $detailed)', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        _grid(
          detailed: detailed,
          spend: {for (var d = 1; d <= 31; d++) d: _p(d * 12345)},
        ),
        size: const Size(320, 640),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
