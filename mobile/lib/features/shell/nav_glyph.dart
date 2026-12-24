import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/control_tokens.dart';

/// The thin line drawings of the four tabs (c-nav), by branch index: Home,
/// Insights, Budgets, Splits. The platform icon fonts are all heavier.
class NavGlyph extends StatelessWidget {
  const NavGlyph(this.tab, {super.key, required this.color});

  final int tab;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(ControlTokens.icon),
    painter: _GlyphPainter(tab, color),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.tab, this.color);

  final int tab;
  final Color color;

  /// The drawings are laid out on a 24 square.
  static const double _grid = 24;
  static const double _mid = _grid / 2;
  static const double _stroke = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _grid);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    void line(double x1, double y1, double x2, double y2) => path
      ..moveTo(x1, y1)
      ..lineTo(x2, y2);
    void circle(double x, double y, double r) =>
        path.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    switch (tab) {
      case 0:
        path
          ..moveTo(3.5, 10.5)
          ..lineTo(12, 3.5)
          ..lineTo(20.5, 10.5)
          ..lineTo(20.5, 20.5)
          ..lineTo(14.5, 20.5)
          ..lineTo(14.5, 14.5)
          ..lineTo(9.5, 14.5)
          ..lineTo(9.5, 20.5)
          ..lineTo(3.5, 20.5)
          ..close();
      case 1:
        line(5, 20, 5, 11);
        line(12, 20, 12, 4);
        line(19, 20, 19, 14);
      case 2:
        // A target, open where the arrow comes in.
        path.addArc(
          Rect.fromCircle(center: const Offset(_mid, _mid), radius: 9),
          0,
          math.pi * 3 / 2,
        );
        circle(_mid, _mid, 4);
        line(_mid, _mid, 20, 4);
      default:
        circle(9, 8, 4);
        path
          ..moveTo(2, 20.5)
          ..cubicTo(2, 13, 16, 13, 16, 20.5)
          ..moveTo(16, 4.5)
          ..cubicTo(20, 5, 20, 11, 16, 11.5)
          ..moveTo(18.5, 15)
          ..cubicTo(21, 16, 22, 18, 22, 20.5);
    }
    canvas.drawPath(path, pen);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.tab != tab || old.color != color;
}
