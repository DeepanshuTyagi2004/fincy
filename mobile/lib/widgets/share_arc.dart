import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/number_tokens.dart';

/// One segment of the arc: its size (paise) and its category colour.
@immutable
class ArcShare {
  const ArcShare({required this.value, required this.color});

  final int value;
  final Color color;

  @override
  bool operator ==(Object other) =>
      other is ArcShare && other.value == value && other.color == color;

  @override
  int get hashCode => Object.hash(value, color);
}

/// The half ring of the insights glimpse card: each share by its category,
/// with [caption] inside. It is a picture: [semanticsLabel] says the numbers,
/// and the card around it opens the page that lists them.
///
/// `ShareArc(shares: tips, caption: '3 changes', semanticsLabel: summary)`
class ShareArc extends StatelessWidget {
  const ShareArc({
    super.key,
    required this.shares,
    required this.caption,
    required this.semanticsLabel,
  });

  final List<ArcShare> shares;
  final String caption;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      image: true,
      label: semanticsLabel,
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: ArcTokens.width / ArcTokens.height,
        child: CustomPaint(
          painter: _ArcPainter(shares, colors.line),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              widthFactor: ArcTokens.radius / ArcTokens.width,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  caption,
                  style: FincyType.s.copyWith(color: colors.soft),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter(this.shares, this.empty);

  final List<ArcShare> shares;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / ArcTokens.width;
    final rect = Rect.fromCircle(
      center: size
          .bottomCenter(Offset.zero)
          .translate(0, -ArcTokens.baseline * unit),
      radius: ArcTokens.radius * unit,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ArcTokens.stroke * unit;
    final sorted = [
      for (final share in shares)
        if (share.value > 0) share,
    ]..sort((a, b) => b.value.compareTo(a.value));
    final total = sorted.fold(0, (sum, share) => sum + share.value);
    if (total == 0) {
      canvas.drawArc(rect, math.pi, math.pi, false, paint..color = empty);
      return;
    }
    var from = 0.0;
    for (final share in sorted) {
      final part = share.value / total;
      // A sliver still shows.
      final sweep = math.max(part - ArcTokens.gap, ArcTokens.gap / 2);
      canvas.drawArc(
        rect,
        math.pi + from * math.pi,
        sweep * math.pi,
        false,
        paint..color = share.color,
      );
      from += part;
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.empty != empty || !listEquals(old.shares, shares);
}
