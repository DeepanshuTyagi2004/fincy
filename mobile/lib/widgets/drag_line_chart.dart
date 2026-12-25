import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/number_tokens.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';

/// One step of the line: [value] places it, [amount] is that value in words.
@immutable
class ChartPoint {
  const ChartPoint({
    required this.label,
    required this.value,
    required this.amount,
    this.note,
  });

  final String label;
  final int value;
  final String amount;
  final String? note;
}

/// A dashed line across the chart, such as a budget.
@immutable
class ChartLimit {
  const ChartLimit({required this.value, required this.label});

  final int value;
  final String label;
}

/// A smooth line you can run a finger along (`ui.curve`): a dotted line stops
/// at each point and a label shows its name, amount and note. A screen reader
/// steps through the points.
///
/// `DragLineChart(points: months, semanticsLabel: l10n.trendsTitle,
///   ticks: const {0: 'Jul', 5: 'Dec'}, onPicked: show)`
class DragLineChart extends StatefulWidget {
  const DragLineChart({
    super.key,
    required this.points,
    required this.semanticsLabel,
    this.slots,
    this.limit,
    this.initial,
    this.onPicked,
    this.ticks = const {},
    this.color,
    this.area = true,
    this.past = const [],
    this.height = CurveTokens.height,
  });

  final List<ChartPoint> points;
  final String semanticsLabel;

  /// Places along the bottom when the points do not fill them (days of a
  /// month not over yet).
  final int? slots;
  final ChartLimit? limit;

  /// Picked at the start; none when null.
  final int? initial;
  final ValueChanged<int>? onPicked;

  /// Words under the plot, by point index.
  final Map<int, String> ticks;

  /// A category's dye; else the ink.
  final Color? color;

  /// An earlier period's points for the same slots, drawn dashed behind the
  /// line; empty for none. Its amount shows beside the picked point's.
  final List<ChartPoint> past;

  /// Tint the space under the line.
  final bool area;
  final double height;

  @override
  State<DragLineChart> createState() => _DragLineChartState();
}

class _DragLineChartState extends State<DragLineChart> {
  late int? _at = widget.initial;

  int get _slots => math.max(
    math.max(widget.slots ?? 0, widget.past.length),
    widget.points.length,
  );

  /// Where point [i] sits, 0 to 1 across.
  double _x(int i) => _slots <= 1 ? 1 / 2 : i / (_slots - 1);

  void _pick(int i) {
    final at = i.clamp(0, widget.points.length - 1);
    if (at == _at) return;
    setState(() => _at = at);
    widget.onPicked?.call(at);
  }

  void _near(double dx, double width) {
    if (width <= 0) return;
    _pick((dx / width * math.max(1, _slots - 1)).round());
  }

  ChartPoint? _pastAt(int i) => widget.past.elementAtOrNull(i);

  String _says(int i) {
    final l10n = AppLocalizations.of(context);
    return [
      for (final p in [widget.points[i], ?_pastAt(i)])
        l10n.chartPoint(p.label, p.amount),
    ].join('. ');
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) return SizedBox(height: widget.height);
    final colors = context.fincyColors;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final at = _at == null ? null : math.min(_at!, points.length - 1);
    final from = at ?? points.length - 1;
    final up = math.min(points.length - 1, from + 1);
    final down = math.max(0, from - 1);
    final room = CurveTokens.tipRoom * scale;
    return Semantics(
      slider: true,
      label: widget.semanticsLabel,
      value: _says(from),
      increasedValue: _says(up),
      decreasedValue: _says(down),
      onIncrease: () => _pick(up),
      onDecrease: () => _pick(down),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _near(d.localPosition.dx, width),
            onHorizontalDragStart: (d) => _near(d.localPosition.dx, width),
            onHorizontalDragUpdate: (d) => _near(d.localPosition.dx, width),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: room,
                  child: at == null
                      ? null
                      : CustomSingleChildLayout(
                          delegate: _Over(_x(at)),
                          child: _tip(points[at], _pastAt(at), colors),
                        ),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    size: Size(width, widget.height),
                    painter: _LinePainter(
                      values: [for (final p in points) p.value],
                      xs: [for (var i = 0; i < points.length; i++) _x(i)],
                      at: at,
                      limit: widget.limit,
                      color: widget.color ?? colors.text,
                      colors: colors,
                      area: widget.area,
                      past: [
                        for (final (i, p) in widget.past.indexed)
                          (x: _x(i), value: p.value),
                      ],
                      textScaler: MediaQuery.textScalerOf(context),
                    ),
                  ),
                ),
                if (widget.ticks.isNotEmpty)
                  SizedBox(
                    height: CurveTokens.tickRow * scale,
                    child: Stack(
                      children: [
                        for (final MapEntry(key: i, value: word)
                            in _ticksThatFit(width).entries)
                          Positioned.fill(
                            child: CustomSingleChildLayout(
                              delegate: _Over(_x(i)),
                              child: Text(
                                word,
                                maxLines: 1,
                                style: FincyType.s.copyWith(color: colors.soft),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// The words that fit under the plot: one at an end gives way to one between
  /// the ends that it would touch.
  Map<int, String> _ticksThatFit(double width) {
    final scaler = MediaQuery.textScalerOf(context);
    (double, double) span(MapEntry<int, String> tick) {
      final words = TextPainter(
        text: TextSpan(text: tick.value, style: FincyType.s),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final left = _Over.leftOf(_x(tick.key), width, words.width);
      final right = left + words.width;
      words.dispose();
      return (left, right);
    }

    bool atEnd(int i) => i == 0 || i == _slots - 1;
    final between = [
      for (final t in widget.ticks.entries)
        if (!atEnd(t.key)) span(t),
    ];
    bool touches(MapEntry<int, String> tick) {
      final (left, right) = span(tick);
      return between.any(
        (b) => left < b.$2 + Space.s8 && b.$1 < right + Space.s8,
      );
    }

    return {
      for (final t in widget.ticks.entries)
        if (!atEnd(t.key) || !touches(t)) t.key: t.value,
    };
  }

  /// The picked point's amount and, beside it, the earlier period's.
  Widget _tip(ChartPoint point, ChartPoint? past, FincyColors colors) {
    Widget words(ChartPoint p, String key, Color color) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          p.amount,
          key: ValueKey(key),
          style: FincyType.amount.copyWith(color: color),
        ),
        Text(
          [p.label, ?p.note].join(' · '),
          style: FincyType.s.copyWith(color: colors.soft),
        ),
      ],
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s24,
        children: [
          words(point, 'chart-tip-amount', colors.text),
          if (past != null) words(past, 'chart-tip-past', colors.soft),
        ],
      ),
    );
  }
}

/// Centres the child over the share [x] of the width, kept inside it.
class _Over extends SingleChildLayoutDelegate {
  const _Over(this.x);

  final double x;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(leftOf(x, size.width, childSize.width), 0);

  /// The left edge of a child [childWidth] wide, centred over [x] and kept
  /// inside [width].
  static double leftOf(double x, double width, double childWidth) =>
      (x * width - childWidth / 2).clamp(
        0.0,
        math.max(0.0, width - childWidth),
      );

  @override
  bool shouldRelayout(_Over old) => old.x != x;
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.values,
    required this.xs,
    required this.at,
    required this.limit,
    required this.color,
    required this.colors,
    required this.area,
    required this.past,
    required this.textScaler,
  });

  final List<int> values;
  final List<double> xs;
  final int? at;
  final ChartLimit? limit;
  final Color color;
  final FincyColors colors;
  final bool area;
  final List<({double x, int value})> past;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final most = past.fold(
      math.max(values.reduce(math.max), limit?.value ?? 0),
      (m, p) => math.max(m, p.value),
    );
    final top = most <= 0 ? 1.0 : most * CurveTokens.headroom;
    double y(int v) => size.height * (1 - math.max(0, v) / top);
    final points = [
      for (final (i, v) in values.indexed) Offset(xs[i] * size.width, y(v)),
    ];
    final line = _smooth(points);

    if (area) {
      final under = Path.from(line)
        ..lineTo(points.last.dx, size.height)
        ..lineTo(points.first.dx, size.height)
        ..close();
      canvas.drawPath(
        under,
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
            color.withValues(alpha: CurveTokens.areaAlpha),
            color.withValues(alpha: 0),
          ]),
      );
    }
    canvas.drawRect(
      Rect.fromLTRB(
        0,
        size.height - CurveTokens.baseline,
        size.width,
        size.height,
      ),
      Paint()..color = colors.faint,
    );
    if (past.length > 1) {
      final earlier = _smooth([
        for (final p in past) Offset(p.x * size.width, y(p.value)),
      ]);
      for (final metric in earlier.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += CurveTokens.limitDash * 2) {
          canvas.drawPath(
            metric.extractPath(d, d + CurveTokens.limitDash),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = colors.soft,
          );
        }
      }
    }
    final cap = limit;
    if (cap != null) {
      _dashes(
        canvas,
        Offset(0, y(cap.value)),
        Offset(size.width, y(cap.value)),
        CurveTokens.limitDash,
        colors.soft,
      );
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = CurveTokens.line
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    // Over the line, on the page's colour, so it can be read.
    if (cap != null) {
      final words = TextPainter(
        text: TextSpan(
          text: cap.label,
          style: FincyType.s.copyWith(color: colors.soft),
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout(maxWidth: size.width);
      final at = Offset(0, y(cap.value) - words.height);
      canvas.drawRect(at & words.size, Paint()..color = colors.bg);
      words.paint(canvas, at);
      words.dispose();
    }
    final picked = at;
    final mark = points[picked ?? points.length - 1];
    if (picked != null) {
      _dashes(
        canvas,
        Offset(mark.dx, 0),
        Offset(mark.dx, size.height),
        CurveTokens.stopDash,
        colors.text,
        gap: CurveTokens.stopGap,
      );
    }
    void stop(Offset center, Color color) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center,
          width: CurveTokens.markWidth,
          height: CurveTokens.markHeight,
        ),
        const Radius.circular(CurveTokens.markWidth),
      ),
      Paint()..color = color,
    );
    if (picked != null && picked < past.length) {
      stop(Offset(mark.dx, y(past[picked].value)), colors.soft);
    }
    stop(mark, color);
  }

  /// Through every point without overshooting one (monotone cubic).
  static Path _smooth(List<Offset> p) {
    final path = Path()..moveTo(p.first.dx, p.first.dy);
    if (p.length < 2) return path;
    final slopes = [
      for (var i = 0; i < p.length - 1; i++)
        (p[i + 1].dy - p[i].dy) / (p[i + 1].dx - p[i].dx),
    ];
    double tangent(int i) {
      if (i == 0) return slopes.first;
      if (i == p.length - 1) return slopes.last;
      final a = slopes[i - 1];
      final b = slopes[i];
      return a * b <= 0 ? 0 : 2 * a * b / (a + b);
    }

    for (var i = 1; i < p.length; i++) {
      final h = (p[i].dx - p[i - 1].dx) * CurveTokens.handle;
      path.cubicTo(
        p[i - 1].dx + h,
        p[i - 1].dy + tangent(i - 1) * h,
        p[i].dx - h,
        p[i].dy - tangent(i) * h,
        p[i].dx,
        p[i].dy,
      );
    }
    return path;
  }

  static void _dashes(
    Canvas canvas,
    Offset from,
    Offset to,
    double dash,
    Color color, {
    double? gap,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    final length = (to - from).distance;
    if (length <= 0) return;
    final unit = (to - from) / length;
    for (var d = 0.0; d < length; d += dash + (gap ?? dash)) {
      canvas.drawLine(
        from + unit * d,
        from + unit * math.min(d + dash, length),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.at != at ||
      old.color != color ||
      old.colors != colors ||
      old.area != area ||
      !listEquals(old.past, past) ||
      old.limit?.value != limit?.value ||
      old.limit?.label != limit?.label ||
      old.textScaler != textScaler ||
      !listEquals(old.values, values) ||
      !listEquals(old.xs, xs);
}
