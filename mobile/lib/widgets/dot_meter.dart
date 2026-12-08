import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/rings_tokens.dart';

/// A row of [total] dots across the full width: the first [lit] in the accent,
/// the next up to [soft] in its soft tint (the earlier period when it was
/// higher), the rest off. Decoration only: the amounts it stands for must also
/// be printed as text nearby.
class DotMeter extends StatelessWidget {
  const DotMeter({
    super.key,
    required this.lit,
    this.soft = 0,
    this.total = CompareTokens.meterDots,
  }) : assert(total > 1);

  final int lit;
  final int soft;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return ExcludeSemantics(
      child: SizedBox(
        width: double.infinity,
        height: CompareTokens.meterHeight,
        child: CustomPaint(
          painter: _MeterPainter(
            total: total,
            lit: lit,
            soft: soft,
            on: colors.accent,
            tint: colors.accentSoft,
            off: colors.dmOff,
          ),
        ),
      ),
    );
  }
}

class _MeterPainter extends CustomPainter {
  const _MeterPainter({
    required this.total,
    required this.lit,
    required this.soft,
    required this.on,
    required this.tint,
    required this.off,
  });

  final int total;
  final int lit;
  final int soft;
  final Color on;
  final Color tint;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    const r = CompareTokens.meterRadius;
    final pitch = (size.width - 2 * r) / (total - 1);
    final y = size.center(Offset.zero).dy;
    final paint = Paint();
    for (var i = 0; i < total; i++) {
      paint.color = i < lit
          ? on
          : i < soft
          ? tint
          : off;
      canvas.drawCircle(Offset(r + i * pitch, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(_MeterPainter old) =>
      old.total != total ||
      old.lit != lit ||
      old.soft != soft ||
      old.on != on ||
      old.tint != tint ||
      old.off != off;
}
