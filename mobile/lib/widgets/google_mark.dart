import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/theme/brand_colors.dart';
import '../app/theme/tokens.dart';

/// Google's "G" mark, painted so it needs no image asset. Decorative: the
/// button that holds it carries the label.
class GoogleMark extends StatelessWidget {
  const GoogleMark({super.key, this.size = Sizes.brandMark});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _GPainter()),
  );
}

class _GPainter extends CustomPainter {
  /// Ring thickness as a share of the mark's size.
  static const _stroke = .2;

  /// Each arc as (start, sweep) in degrees, clockwise from three o'clock.
  /// The gap between the red and blue arcs is the G's opening.
  static const _arcs = [
    (BrandColors.googleBlue, 0.0, 45.0),
    (BrandColors.googleGreen, 45.0, 95.0),
    (BrandColors.googleYellow, 140.0, 70.0),
    (BrandColors.googleRed, 210.0, 110.0),
  ];

  static double _rad(double degrees) => degrees * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * _stroke;
    final radius = (size.width - stroke) / 2;
    final centre = size.center(Offset.zero);
    final ring = Rect.fromCircle(center: centre, radius: radius);
    for (final (colour, start, sweep) in _arcs) {
      canvas.drawArc(
        ring,
        _rad(start),
        _rad(sweep),
        false,
        Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
    }
    // The crossbar, from the centre out to the ring's outer edge.
    canvas.drawRect(
      Rect.fromLTRB(
        centre.dx,
        centre.dy - stroke / 2,
        centre.dx + radius + stroke / 2,
        centre.dy + stroke / 2,
      ),
      Paint()..color = BrandColors.googleBlue,
    );
  }

  @override
  bool shouldRepaint(_GPainter oldDelegate) => false;
}
