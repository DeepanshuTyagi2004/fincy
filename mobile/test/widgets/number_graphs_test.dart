import 'package:fincy/app/theme/pigments.dart';
import 'package:fincy/widgets/drag_line_chart.dart';
import 'package:fincy/widgets/month_grid.dart';
import 'package:fincy/widgets/month_wave.dart';
import 'package:fincy/widgets/rolling_number.dart';
import 'package:fincy/widgets/share_arc.dart';
import 'package:fincy/widgets/silk.dart';
import 'package:fincy/widgets/silk_columns.dart';
import 'package:fincy/widgets/thread_meter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
  bool disableAnimations = false,
  bool settle = true,
}) => pumpFincy(
  tester,
  Scaffold(body: SingleChildScrollView(child: child)),
  dark: dark,
  textScale: textScale,
  size: size,
  disableAnimations: disableAnimations,
  settle: settle,
);

const _points = [
  ChartPoint(label: 'Oct', value: 100, amount: '₹1', note: 'calm'),
  ChartPoint(label: 'Nov', value: 400, amount: '₹4'),
  ChartPoint(label: 'Dec', value: 200, amount: '₹2'),
];

const _columns = [
  SilkColumn(label: 'Oct', value: 0, amount: '₹0'),
  SilkColumn(label: 'Nov', value: 50, amount: '₹50'),
  SilkColumn(label: 'Dec', value: 100, amount: '₹99,99,99,999'),
];

final _lines = [
  const WavePayment(day: 3, paise: 100),
  WavePayment(day: 3, paise: 90000, pigment: Pigments.of('food')),
  const WavePayment(day: 10, paise: 5000),
];

void main() {
  testWidgets('rolling digits: still first, roll on change, one value', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, const RollingNumber('₹940'));
    expect(isStill(tester), isTrue);
    expect(find.bySemanticsLabel('₹940'), findsOneWidget);
    await _pump(tester, const RollingNumber('₹1,240'), settle: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(isStill(tester), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('rolling digits do not move under reduced motion', (
    tester,
  ) async {
    await _pump(tester, const RollingNumber('1'), disableAnimations: true);
    await _pump(
      tester,
      const RollingNumber('7'),
      disableAnimations: true,
      settle: false,
    );
    await tester.pump();
    expect(find.text('7'), findsOneWidget);
    expect(find.text('1'), findsNothing);
  });

  testWidgets('the meter is clamped and says its share', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      const ThreadMeter(value: 1.3, label: 'Food', color: Color(0xFF000001)),
    );
    final node = tester.getSemantics(find.byType(ThreadMeter));
    expect(node.value, '130 percent');
    expect(tester.takeException(), isNull);
    await _pump(tester, const ThreadMeter(value: double.nan));
    expect(tester.getSemantics(find.byType(ThreadMeter)).value, '0 percent');
    semantics.dispose();
  });

  testWidgets('silk columns: tap, drag and the screen reader choose', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var chosen = 2;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, set) => SilkColumns(
          columns: _columns,
          selected: chosen,
          onSelected: (i) => set(() => chosen = i),
          semanticsLabel: 'Six months',
        ),
      ),
      size: smallPhone,
    );
    expect(find.byType(Silk), findsOneWidget);
    expect(find.text('₹99,99,99,999'), findsOneWidget);
    await tester.tap(find.text('Oct'));
    await tester.pumpAndSettle();
    expect(chosen, 0);
    await tester.drag(find.byType(SilkColumns), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(chosen, 2);
    tester.semantics.tap(find.semantics.byLabel('Nov, ₹50'));
    await tester.pumpAndSettle();
    expect(chosen, 1);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('month grid: days say their amount, the future is off', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final tapped = <int>[];
    Widget grid({bool hide = false}) => FincyMonthGrid(
      month: DateTime(2026, 12),
      today: DateTime(2026, 12, 23),
      days: {
        3: (paise: 94000, pigment: Pigments.of('food')),
        23: (paise: 9999999999, pigment: null),
      },
      selected: 3,
      onSelected: tapped.add,
      hideAmounts: hide,
    );
    await _pump(tester, grid());
    expect(find.text('940'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('3 December, ₹940')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('month-day-3')));
    await tester.tap(find.byKey(const ValueKey('month-day-24')));
    expect(tapped, [3]);
    await _pump(tester, grid(hide: true));
    expect(find.text('940'), findsNothing);
    expect(find.byKey(const ValueKey('month-bar-3')), findsOneWidget);
    semantics.dispose();
  });

  for (final dark in [true, false]) {
    testWidgets('month grid fits a small phone at 200% text, dark: $dark', (
      tester,
    ) async {
      await _pump(
        tester,
        FincyMonthGrid(
          month: DateTime(2026, 11),
          today: DateTime(2026, 12, 23),
          days: const {30: (paise: 9999999999, pigment: null)},
        ),
        textScale: 2,
        size: smallPhone,
        dark: dark,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the wave: tap, drag and the screen reader pick a day', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    int? picked;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, set) => MonthWave(
          days: 31,
          today: 23,
          payments: _lines,
          picked: picked,
          onPicked: (day) => set(() => picked = day),
          semanticsLabel: 'December',
          dayLabel: (day) => '$day December',
        ),
      ),
    );
    final left = tester.getTopLeft(find.byType(MonthWave));
    // 350 wide inside the insets: 11.29 a day.
    await tester.tapAt(left + const Offset(20 + 11.29 * 2.5, 60));
    await tester.pumpAndSettle();
    expect(picked, 3);
    await tester.dragFrom(left + const Offset(60, 60), const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(picked, 23);
    tester.semantics.decrease(find.semantics.byLabel('December'));
    await tester.pumpAndSettle();
    expect(picked, 22);
    tester.semantics.increase(find.semantics.byLabel('December'));
    await tester.pumpAndSettle();
    expect(picked, 23);
    expect(tester.getSemantics(find.byType(MonthWave)).value, '23 December');
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('the wave is still under reduced motion', (tester) async {
    Widget wave(int? picked) => MonthWave(
      days: 30,
      today: 30,
      payments: _lines,
      picked: picked,
      onPicked: (_) {},
      semanticsLabel: 'April',
      dayLabel: (day) => '$day',
    );
    await _pump(tester, wave(null), disableAnimations: true, settle: false);
    await tester.pump();
    expect(isStill(tester), isTrue);
    await _pump(tester, wave(3), disableAnimations: true, settle: false);
    await tester.pump();
    expect(isStill(tester), isTrue);
  });

  testWidgets('the line chart shows the earlier period beside the picked day', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      const DragLineChart(
        points: _points,
        semanticsLabel: 'Compare',
        initial: 0,
        past: [
          ChartPoint(label: '1 Nov', value: 500, amount: '₹5'),
          ChartPoint(label: '2 Nov', value: 700, amount: '₹7'),
        ],
      ),
    );
    final past = find.byKey(const ValueKey('chart-tip-past'));
    expect(tester.widget<Text>(past).data, '₹5');
    expect(find.text('1 Nov'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(DragLineChart)).value,
      endsWith('1 Nov, ₹5'),
    );
    // A day the earlier period does not have shows this period alone.
    tester.semantics.increase(find.semantics.byLabel('Compare'));
    await tester.pump();
    expect(tester.widget<Text>(past).data, '₹7');
    tester.semantics.increase(find.semantics.byLabel('Compare'));
    await tester.pump();
    expect(past, findsNothing);
    semantics.dispose();
  });

  testWidgets('the line chart: drag, tap and the screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final picked = <int>[];
    await _pump(
      tester,
      DragLineChart(
        points: _points,
        semanticsLabel: 'Trend',
        slots: 5,
        limit: const ChartLimit(value: 300, label: 'Budget'),
        ticks: const {0: 'Oct', 4: 'Feb'},
        onPicked: picked.add,
      ),
    );
    final tip = find.byKey(const ValueKey('chart-tip-amount'));
    expect(tip, findsNothing);
    final chart = tester.getRect(find.byType(DragLineChart));
    await tester.tapAt(chart.centerLeft + const Offset(4, 0));
    await tester.pump();
    expect(tester.widget<Text>(tip).data, '₹1');
    expect(find.text('Oct · calm'), findsOneWidget);
    await tester.dragFrom(chart.center, Offset(chart.width / 2 - 4, 0));
    await tester.pump();
    expect(picked.last, 2);
    tester.semantics.decrease(find.semantics.byLabel('Trend'));
    await tester.pump();
    expect(picked.last, 1);
    tester.semantics.increase(find.semantics.byLabel('Trend'));
    await tester.pump();
    expect(picked.last, 2);
    expect(tester.getSemantics(find.byType(DragLineChart)).value, 'Dec, ₹2');
    semantics.dispose();
  });

  testWidgets('an end label that would touch the one between is left out', (
    tester,
  ) async {
    Future<void> show(int today) => _pump(
      tester,
      DragLineChart(
        points: _points,
        semanticsLabel: 'Trend',
        slots: 31,
        ticks: {0: '1 Dec', today: 'Today', 30: '31'},
      ),
    );
    await show(1);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('1 Dec'), findsNothing);
    expect(find.text('31'), findsOneWidget);
    await show(15);
    expect(find.text('1 Dec'), findsOneWidget);
    await show(29);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('31'), findsNothing);
  });

  testWidgets('the line chart takes one point, none, and big text', (
    tester,
  ) async {
    await _pump(
      tester,
      const DragLineChart(points: [], semanticsLabel: 'Trend'),
    );
    await _pump(
      tester,
      const DragLineChart(
        points: [ChartPoint(label: 'Dec', value: 0, amount: '₹0')],
        semanticsLabel: 'Trend',
        initial: 0,
        area: false,
      ),
      textScale: 2,
      size: smallPhone,
      dark: false,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the share arc says its summary, with or without shares', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final shares in [
      const <ArcShare>[],
      const [
        ArcShare(value: 1, color: Color(0xFF000001)),
        ArcShare(value: 999, color: Color(0xFF000002)),
      ],
    ]) {
      await _pump(
        tester,
        ShareArc(
          shares: shares,
          caption: '3 changes',
          semanticsLabel: 'Food most',
        ),
        textScale: 2,
        size: smallPhone,
      );
      expect(find.bySemanticsLabel('Food most'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    semantics.dispose();
  });

  testWidgets('pictures repaint only when their data changes', (tester) async {
    CustomPainter painter(Type of) => tester
        .widget<CustomPaint>(
          find.descendant(
            of: find.byType(of),
            matching: find.byType(CustomPaint),
          ),
        )
        .painter!;

    // Equal values in new objects: nothing to redraw.
    Future<CustomPainter> arc(int value) async {
      await _pump(
        tester,
        ShareArc(
          shares: [ArcShare(value: value, color: const Color(0xFF000001))],
          caption: 'c',
          semanticsLabel: 's',
        ),
      );
      return painter(ShareArc);
    }

    final one = await arc(1);
    expect((await arc(1)).shouldRepaint(one), isFalse);
    expect((await arc(2)).shouldRepaint(one), isTrue);

    Future<CustomPainter> wave(int paise) async {
      await _pump(
        tester,
        MonthWave(
          days: 31,
          today: 23,
          payments: [WavePayment(day: 1, paise: paise)],
          onPicked: (_) {},
          semanticsLabel: 'December',
          dayLabel: (day) => '$day',
        ),
      );
      return painter(MonthWave);
    }

    final still = await wave(5);
    expect((await wave(5)).shouldRepaint(still), isFalse);
    expect((await wave(6)).shouldRepaint(still), isTrue);
    expect({
      WavePayment(day: 1, paise: int.parse('5')),
      WavePayment(day: 1, paise: int.parse('5')),
      ArcShare(value: int.parse('5'), color: const Color(0xFF000001)),
      ArcShare(value: int.parse('5'), color: const Color(0xFF000001)),
    }, hasLength(2));

    Future<CustomPainter> curve(List<ChartPoint> points) async {
      await _pump(
        tester,
        DragLineChart(points: points, semanticsLabel: 'Trend'),
      );
      return painter(DragLineChart);
    }

    final first = await curve(_points);
    expect((await curve([..._points])).shouldRepaint(first), isFalse);
    expect((await curve(_points.sublist(1))).shouldRepaint(first), isTrue);

    await _pump(
      tester,
      SizedBox(
        height: 200,
        child: SilkColumns(columns: const [], selected: 0, onSelected: (_) {}),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
