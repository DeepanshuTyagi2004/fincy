import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/profile_tokens.dart';
import '../app/theme/tokens.dart';

/// A line through [values], one point per equal-width slot, oldest first: the
/// line and its points in the accent over a soft accent fill, the newest point
/// lit with a halo, and [limit] (a budget) as a dashed line across the chart.
/// A null value is a slot with no data; the line starts at the first value.
/// Decoration only: the amounts it stands for must also be printed as text
/// nearby, and a parent gives it a label.
class FincyLineChart extends StatelessWidget {
  const FincyLineChart({
    super.key,
    required this.values,
    this.limit,
    this.height = LineChartTokens.height,
  });

  final List<int?> values;
  final int? limit;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return ExcludeSemantics(
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: CustomPaint(
          painter: _LinePainter(
            values: values,
            limit: limit,
            line: colors.accent,
            fill: colors.accentSoft,
            rule: colors.text3,
          ),
        ),
      ),
    );
  }
}

/// A short sample of the dashed limit line, for a legend.
class LimitDash extends StatelessWidget {
  const LimitDash({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: LineChartTokens.limitStroke,
      child: CustomPaint(painter: _DashPainter(context.fincyColors.text3)),
    ),
  );
}

/// Draws a dashed horizontal line from [from] to [to] at height [y].
void _dashes(Canvas canvas, double from, double to, double y, Color colour) {
  final paint = Paint()
    ..color = colour
    ..strokeWidth = LineChartTokens.limitStroke
    ..strokeCap = StrokeCap.round;
  const step = LineChartTokens.dash + LineChartTokens.gap;
  for (var x = from; x < to; x += step) {
    final end = x + LineChartTokens.dash;
    canvas.drawLine(Offset(x, y), Offset(end < to ? end : to, y), paint);
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) =>
      _dashes(canvas, 0, size.width, size.center(Offset.zero).dy, colour);

  @override
  bool shouldRepaint(_DashPainter old) => old.colour != colour;
}

class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.values,
    required this.limit,
    required this.line,
    required this.fill,
    required this.rule,
  });

  final List<int?> values;
  final int? limit;
  final Color line;
  final Color fill;
  final Color rule;

  @override
  void paint(Canvas canvas, Size size) {
    // The tallest thing drawn sets the scale: the limit or the highest value.
    var top = limit ?? 0;
    for (final v in values) {
      if (v != null && v > top) top = v;
    }
    if (top <= 0) top = 1;
    const pad = LineChartTokens.halo;
    final floor = size.height - pad;
    double yOf(int v) => floor - (floor - pad) * v / top;

    final cap = limit;
    if (cap != null && cap > 0) {
      _dashes(canvas, 0, size.width, yOf(cap), rule);
    }

    final points = [
      for (final (i, v) in values.indexed)
        if (v != null)
          Offset(ChartSlots.centre(size, i, values.length).dx, yOf(v)),
    ];
    if (points.isEmpty) return;

    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      final area = Path.from(path)
        ..lineTo(points.last.dx, floor)
        ..lineTo(points.first.dx, floor)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [fill, fill.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = LineChartTokens.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final dot = Paint()..color = line;
    for (final p in points.take(points.length - 1)) {
      canvas.drawCircle(p, LineChartTokens.point, dot);
    }
    // The newest point: a soft halo, then the lit dot.
    canvas.drawCircle(points.last, LineChartTokens.halo, Paint()..color = fill);
    canvas.drawCircle(points.last, LineChartTokens.pointNow, dot);
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      !listEquals(old.values, values) ||
      old.limit != limit ||
      old.line != line ||
      old.fill != fill ||
      old.rule != rule;
}
