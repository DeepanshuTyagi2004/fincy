import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/profile_tokens.dart';
import 'package:fincy/widgets/line_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/colour_canvas.dart';
import '../support/pump_fincy.dart';

CustomPainter _painter(WidgetTester tester, [Type of = FincyLineChart]) =>
    tester
        .widget<CustomPaint>(
          find.descendant(
            of: find.byType(of),
            matching: find.byType(CustomPaint),
          ),
        )
        .painter!;

const _size = Size(280, LineChartTokens.height);

void main() {
  testWidgets('a point per value at its slot centre, the newest lit with a '
      'halo, the limit dashed', (tester) async {
    final c = FincyColors.dark;
    await pumpFincy(
      tester,
      const Scaffold(
        body: FincyLineChart(values: [null, 50, 100, 200], limit: 100),
      ),
    );
    final canvas = ColourCanvas();
    _painter(tester).paint(canvas, _size);

    // Three values: two plain points, then the halo and the lit point.
    expect(
      [for (final d in canvas.circles) d.radius],
      [
        LineChartTokens.point,
        LineChartTokens.point,
        LineChartTokens.halo,
        LineChartTokens.pointNow,
      ],
    );
    expect(
      [for (final d in canvas.circles) argb(d.colour)],
      [argb(c.accent), argb(c.accent), argb(c.accentSoft), argb(c.accent)],
    );
    // Slot centres of four equal slots; the null slot has no point.
    expect([for (final d in canvas.circles) d.at.dx], [105, 175, 245, 245]);
    // The highest value sits at the top padding, zero would sit at the floor.
    const top = LineChartTokens.halo;
    const floor = LineChartTokens.height - LineChartTokens.halo;
    expect(canvas.circles.last.at.dy, top);
    expect(canvas.circles.first.at.dy, floor - (floor - top) * 50 / 200);

    // The soft area under the line, then the line itself.
    expect(
      [for (final p in canvas.paths) p.style],
      [PaintingStyle.fill, PaintingStyle.stroke],
    );
    expect(argb(canvas.paths.last.colour), argb(c.accent));

    // The limit: dashes across the full width at the limit's height.
    expect(canvas.lines, isNotEmpty);
    expect(canvas.lines.first.from.dx, 0);
    expect(
      canvas.lines.last.to.dx,
      greaterThan(_size.width - LineChartTokens.dash - LineChartTokens.gap),
    );
    expect(
      canvas.lines.every(
        (l) =>
            l.from.dy == floor - (floor - top) * 100 / 200 &&
            argb(l.colour) == argb(c.text3),
      ),
      isTrue,
    );
  });

  testWidgets('the limit sets the scale when every value is under it', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(body: FincyLineChart(values: [10, 20], limit: 40)),
    );
    final canvas = ColourCanvas();
    _painter(tester).paint(canvas, _size);
    expect(canvas.lines.first.from.dy, LineChartTokens.halo);
    expect(canvas.circles.last.at.dy, LineChartTokens.height / 2);
  });

  testWidgets('one value is a lit point with no line; no value draws only '
      'the limit; nothing at all draws nothing', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(body: FincyLineChart(values: [null, 7])),
    );
    var canvas = ColourCanvas();
    _painter(tester).paint(canvas, _size);
    expect(canvas.paths, isEmpty);
    expect(canvas.lines, isEmpty);
    expect(canvas.circles, hasLength(2));

    await pumpFincy(
      tester,
      const Scaffold(body: FincyLineChart(values: [null, null], limit: 5)),
    );
    canvas = ColourCanvas();
    _painter(tester).paint(canvas, _size);
    expect(canvas.circles, isEmpty);
    expect(canvas.lines, isNotEmpty);

    await pumpFincy(
      tester,
      const Scaffold(body: FincyLineChart(values: [0, 0], limit: 0)),
    );
    canvas = ColourCanvas();
    _painter(tester).paint(canvas, _size);
    expect(canvas.lines, isEmpty);
    // All zero: the points rest on the floor.
    expect(
      canvas.circles.every(
        (d) => d.at.dy == LineChartTokens.height - LineChartTokens.halo,
      ),
      isTrue,
    );
  });

  testWidgets('repaints when a value, the limit or the theme changes', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(body: FincyLineChart(values: [1, 2], limit: 3)),
    );
    final first = _painter(tester);
    await pumpFincy(
      tester,
      const Scaffold(body: FincyLineChart(values: [1, 3], limit: 3)),
    );
    final second = _painter(tester);
    await pumpFincy(
      tester,
      const Scaffold(body: FincyLineChart(values: [1, 3], limit: 4)),
    );
    final third = _painter(tester);
    await pumpFincy(
      tester,
      const Scaffold(body: FincyLineChart(values: [1, 3], limit: 4)),
      dark: false,
    );
    final light = _painter(tester);
    expect(second.shouldRepaint(first), isTrue);
    expect(third.shouldRepaint(second), isTrue);
    expect(light.shouldRepaint(third), isTrue);
    expect(third.shouldRepaint(third), isFalse);
  });

  testWidgets('the legend sample is a dashed line in the rule colour', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: SizedBox(width: LineChartTokens.legendDash, child: LimitDash()),
      ),
    );
    final dark = _painter(tester, LimitDash);
    final canvas = ColourCanvas();
    dark.paint(canvas, const Size(LineChartTokens.legendDash, 1));
    expect(canvas.lines, hasLength(2));
    expect(canvas.lines.last.to.dx, 12);
    expect(argb(canvas.lines.first.colour), argb(FincyColors.dark.text3));
    await pumpFincy(
      tester,
      const Scaffold(
        body: SizedBox(width: LineChartTokens.legendDash, child: LimitDash()),
      ),
      dark: false,
    );
    final light = _painter(tester, LimitDash);
    expect(light.shouldRepaint(dark), isTrue);
    expect(light.shouldRepaint(light), isFalse);
  });
}
