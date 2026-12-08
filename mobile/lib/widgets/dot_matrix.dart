import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/tokens.dart';

/// 5x7 dot font copied from the prototype's `G` table (0-9, comma, full stop)
/// plus the percent sign, plus and minus (U+2212) for changes.
const Map<String, List<String>> _glyphs = {
  '0': ['01110', '10001', '10011', '10101', '11001', '10001', '01110'],
  '1': ['00100', '01100', '00100', '00100', '00100', '00100', '01110'],
  '2': ['01110', '10001', '00001', '00010', '00100', '01000', '11111'],
  '3': ['11111', '00010', '00100', '00010', '00001', '10001', '01110'],
  '4': ['00010', '00110', '01010', '10010', '11111', '00010', '00010'],
  '5': ['11111', '10000', '11110', '00001', '00001', '10001', '01110'],
  '6': ['00110', '01000', '10000', '11110', '10001', '10001', '01110'],
  '7': ['11111', '00001', '00010', '00100', '01000', '01000', '01000'],
  '8': ['01110', '10001', '10001', '01110', '10001', '10001', '01110'],
  '9': ['01110', '10001', '10001', '01111', '00001', '00010', '01100'],
  ',': ['00', '00', '00', '00', '00', '01', '10'],
  '.': ['00', '00', '00', '00', '00', '00', '10'],
  '%': ['11001', '11010', '00010', '00100', '01000', '01011', '10011'],
  '+': ['00000', '00100', '00100', '11111', '00100', '00100', '00000'],
  '\u2212': ['00000', '00000', '00000', '11111', '00000', '00000', '00000'],
};

const int _glyphRows = 7;

/// A dot's extent in radii: centre-to-centre pitch excludes the outer half-dot
/// on each side.
const int _radiiPerDot = 2;

/// How long one dot takes to pop from 20% to full size.
const Duration _popDuration = FincyDurations.dotPop;

enum _Tone { off, on, accent }

class _Dot {
  const _Dot(this.x, this.y, this.tone, this.order);
  final double x;
  final double y;
  final _Tone tone;

  /// Position in the pop-in sequence; unlit dots do not animate.
  final int order;
}

/// Numbers and charts drawn as dots on a faint dot grid (MOTION.md §5).
///
/// A chart is decoration over a real value: [semanticsLabel] carries the
/// number it shows, and the exact amount should also be printed in text nearby.
class DotMatrix extends StatefulWidget {
  /// [text] in the 5x7 font. Characters outside 0-9 , . % + \u2212 are skipped.
  const DotMatrix.digits(
    String text, {
    super.key,
    this.step = Sizes.dotDigitStep,
    this.radius = Sizes.dotRadius,
    this.on,
    this.delay = Duration.zero,
  }) : semanticsLabel = text,
       _digits = text,
       _values = const [],
       _rows = 0,
       _cols = 0,
       _accentIndex = -1;

  /// One column group per value; each lights its bottom `value` rows.
  /// The group at [accentIndex] is lit in the accent colour (today, this month).
  const DotMatrix.bars(
    List<int> values, {
    super.key,
    required this.semanticsLabel,
    int rows = Sizes.dotChartRows,
    int cols = 1,
    int accentIndex = -1,
    this.step = Sizes.dotChartStep,
    this.radius = Sizes.dotRadius,
    this.on,
    this.delay = Duration.zero,
  }) : _digits = null,
       _values = values,
       _rows = rows,
       _cols = cols,
       _accentIndex = accentIndex;

  final String semanticsLabel;
  final double step;
  final double radius;

  /// Lit colour; defaults to the `dmOn` token.
  final Color? on;

  /// Wait before the first dot pops (about 240 ms after the card, MOTION.md).
  final Duration delay;

  final String? _digits;
  final List<int> _values;
  final int _rows;
  final int _cols;
  final int _accentIndex;

  @override
  State<DotMatrix> createState() => _DotMatrixState();
}

class _DotMatrixState extends State<DotMatrix>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  late List<_Dot> _dots;
  late Size _size;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    _layout();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _play();
  }

  @override
  void didUpdateWidget(DotMatrix old) {
    super.didUpdateWidget(old);
    if (old.semanticsLabel != widget.semanticsLabel ||
        old._values.join(',') != widget._values.join(',') ||
        old.step != widget.step ||
        old.radius != widget.radius) {
      _layout();
      _play();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Dots pop in one after another, or sit at their final state when the
  /// system asks for reduced motion.
  void _play() {
    final lit = _dots.where((d) => d.tone != _Tone.off).length;
    _controller.duration = widget.delay + FincyStagger.dot * lit + _popDuration;
    if (_reduced) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  void _layout() {
    final digits = widget._digits;
    final laid = digits != null ? _layoutDigits(digits) : _layoutBars();
    _dots = laid.$1;
    _size = laid.$2;
  }

  (List<_Dot>, Size) _layoutDigits(String text) {
    final step = widget.step;
    final r = widget.radius;
    final dots = <_Dot>[];
    var x = 0.0;
    var order = 0;
    for (final ch in text.split('')) {
      final glyph = _glyphs[ch];
      if (glyph == null) continue;
      for (var row = 0; row < _glyphRows; row++) {
        for (var col = 0; col < glyph[row].length; col++) {
          final lit = glyph[row][col] == '1';
          dots.add(
            _Dot(
              x + col * step + r,
              row * step + r,
              lit ? _Tone.on : _Tone.off,
              lit ? order++ : 0,
            ),
          );
        }
      }
      x += (glyph[0].length + 1) * step;
    }
    final width = x > 0 ? x - step : 0.0;
    return (dots, Size(width, _glyphRows * step));
  }

  (List<_Dot>, Size) _layoutBars() {
    final step = widget.step;
    final r = widget.radius;
    final rows = widget._rows;
    final dots = <_Dot>[];
    for (var g = 0; g < widget._values.length; g++) {
      for (var c = 0; c < widget._cols; c++) {
        final x = (g * widget._cols + c) * step + r;
        for (var y = 0; y < rows; y++) {
          final lit = y < widget._values[g];
          dots.add(
            _Dot(
              x,
              (rows - 1 - y) * step + r,
              !lit
                  ? _Tone.off
                  : g == widget._accentIndex
                  ? _Tone.accent
                  : _Tone.on,
              g * FincyStagger.barColumnStride + y,
            ),
          );
        }
      }
    }
    final columns = widget._values.length * widget._cols;
    final dotExtent = r * _radiiPerDot;
    final width = columns > 0 ? (columns - 1) * step + dotExtent : 0.0;
    final height = rows > 0 ? (rows - 1) * step + dotExtent : 0.0;
    return (dots, Size(width, height));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      label: widget.semanticsLabel,
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: CustomPaint(
            size: _size,
            painter: _DotPainter(
              dots: _dots,
              radius: widget.radius,
              off: colors.dmOff,
              on: widget.on ?? colors.dmOn,
              accent: colors.accent,
              delay: widget.delay,
              total: _controller.duration!,
              progress: _controller,
            ),
          ),
        ),
      ),
    );
  }
}

/// Fractional milliseconds, so staggers shorter than a frame keep their order.
double _millis(Duration d) =>
    d.inMicroseconds / Duration.microsecondsPerMillisecond;

class _DotPainter extends CustomPainter {
  _DotPainter({
    required this.dots,
    required this.radius,
    required this.off,
    required this.on,
    required this.accent,
    required this.delay,
    required this.total,
    required this.progress,
  }) : super(repaint: progress);

  final List<_Dot> dots;
  final double radius;
  final Color off;
  final Color on;
  final Color accent;
  final Duration delay;
  final Duration total;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final elapsed = _millis(total) * progress.value;
    final paint = Paint();
    for (final dot in dots) {
      final center = Offset(dot.x, dot.y);
      paint.color = off;
      canvas.drawCircle(center, radius, paint);
      if (dot.tone == _Tone.off) continue;
      final start = _millis(delay) + dot.order * _millis(FincyStagger.dot);
      final t = ((elapsed - start) / _millis(_popDuration)).clamp(0.0, 1.0);
      paint.color = dot.tone == _Tone.accent ? accent : on;
      canvas.drawCircle(
        center,
        radius *
            (FincyMotion.dotStartScale +
                (1 - FincyMotion.dotStartScale) *
                    FincyCurves.overshoot.transform(t)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DotPainter old) =>
      old.dots != dots ||
      old.radius != radius ||
      old.off != off ||
      old.on != on ||
      old.accent != accent;
}
