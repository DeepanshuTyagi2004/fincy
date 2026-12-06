import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/rings_tokens.dart';

/// A ring of [total] dots; the first [lit] are on and the first [teal] of
/// those use the accent (prototype `dotArc()`). Decoration only: the number it
/// shows must also be printed as text nearby.
class DotArc extends StatelessWidget {
  const DotArc({
    super.key,
    required this.total,
    required this.lit,
    this.teal = 0,
    this.radius = DotArcTokens.defaultRadius,
  });

  final int total;
  final int lit;
  final int teal;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final box = radius * 2 + DotArcTokens.margin;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(box),
        painter: _ArcPainter(
          total: total,
          lit: lit,
          teal: teal,
          radius: radius,
          off: colors.dmOff,
          on: colors.dmOn,
          accent: colors.accent,
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter({
    required this.total,
    required this.lit,
    required this.teal,
    required this.radius,
    required this.off,
    required this.on,
    required this.accent,
  });

  final int total;
  final int lit;
  final int teal;
  final double radius;
  final Color off;
  final Color on;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final paint = Paint();
    for (var i = 0; i < total; i++) {
      final angle = 2 * math.pi * i / total;
      paint.color = i >= lit ? off : (i < teal ? accent : on);
      canvas.drawCircle(
        centre + Offset(math.sin(angle), -math.cos(angle)) * radius,
        DotArcTokens.dotRadius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.total != total ||
      old.lit != lit ||
      old.teal != teal ||
      old.radius != radius ||
      old.off != off ||
      old.on != on ||
      old.accent != accent;
}
