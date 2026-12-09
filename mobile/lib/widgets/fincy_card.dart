import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';

/// Every box in the app, in the "Lit edge" style (#80): a near-black gradient
/// card, a hairline ring and light catching only the top edge. [selected] is
/// the selected or primary card: a teal ring, a teal tint glowing down from
/// the top and a soft teal glow behind. No backdrop blur, so a card is opaque
/// and costs nothing to draw over moving content.
///
/// [style] replaces the card's colours (the primary button's lit gradient).
/// [onTap] makes the whole card one tap target with an ink response clipped to
/// its shape. A [radius] of [Radii.pill] on a square child gives a circle.
/// [flatBottom] squares the bottom corners, for a surface that runs off the
/// bottom of the screen (a sheet, a pinned action bar).
class FincyCard extends StatelessWidget {
  const FincyCard({
    super.key,
    required this.child,
    this.radius = Radii.card,
    this.padding = EdgeInsets.zero,
    this.selected = false,
    this.style,
    this.onTap,
    this.flatBottom = false,
    this.raised = false,
  });

  /// Inner padding of a box that holds text: 20 across, 16 down (#80).
  static const inset = EdgeInsets.symmetric(
    horizontal: LitTokens.padX,
    vertical: LitTokens.padY,
  );

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool selected;
  final LitStyle? style;
  final VoidCallback? onTap;
  final bool flatBottom;

  /// A card floating above the page (a snackbar): surface2 fading to surface
  /// with a soft shadow, so it reads above the content under it.
  final bool raised;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final lit =
        style ??
        (raised
            ? LitStyle(
                top: colors.surface2,
                bottom: colors.surface,
                ring: colors.litCard.ring,
                edge: colors.litCard.edge,
                glow: BoxShadow(
                  color: colors.ink.withValues(
                    alpha: LitTokens.raisedShadowAlpha,
                  ),
                  blurRadius: LitTokens.raisedBlur,
                  offset: LitTokens.raisedOffset,
                ),
              )
            : (selected ? colors.litSelected : colors.litCard));
    final corner = Radius.circular(radius);
    final shape = flatBottom
        ? BorderRadius.vertical(top: corner)
        : BorderRadius.all(corner);
    final glow = lit.glow;
    final tint = lit.tint;

    Widget content = Padding(padding: padding, child: child);
    if (onTap != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onTap, borderRadius: shape, child: content),
      );
    }
    if (tint != null) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1,
            colors: [tint, tint.withValues(alpha: 0)],
            stops: const [0, LitTokens.tintStop],
            transform: const _TopEllipse(),
          ),
        ),
        child: content,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [lit.top, lit.bottom],
        ),
        // The CSS ring `0 0 0 1px` sits outside the box, so the top light
        // stays just inside it.
        border: Border.all(
          color: lit.ring,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
        boxShadow: [?glow],
      ),
      child: CustomPaint(
        foregroundPainter: LitEdgePainter(color: lit.edge, shape: shape),
        child: content,
      ),
    );
  }
}

/// The CSS `inset 0 1px 0 edge`: the band between the rounded shape and the
/// same shape moved down 1 px, so the light thins out along the corners.
class LitEdgePainter extends CustomPainter {
  const LitEdgePainter({required this.color, required this.shape});

  final Color color;
  final BorderRadius shape;

  @override
  void paint(Canvas canvas, Size size) {
    // Corners larger than the box (a pill) shrink to fit, as CSS does.
    final box = shape.toRRect(Offset.zero & size).scaleRadii();
    final band = Path.combine(
      PathOperation.difference,
      Path()..addRRect(box),
      Path()..addRRect(box.shift(const Offset(0, 1))),
    );
    canvas.drawPath(band, Paint()..color = color);
  }

  @override
  bool shouldRepaint(LitEdgePainter old) =>
      old.color != color || old.shape != shape;
}

/// Stretches the selected card's round tint into the CSS ellipse
/// `120% 140% at 50% 0%`: [LitTokens.tintRadiusX] of the width across and
/// [LitTokens.tintRadiusY] of the height down, centred on the top edge.
class _TopEllipse extends GradientTransform {
  const _TopEllipse();

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final side = bounds.shortestSide;
    final x = bounds.center.dx;
    final y = bounds.top;
    return Matrix4.translationValues(x, y, 0)
      ..multiply(
        Matrix4.diagonal3Values(
          LitTokens.tintRadiusX * bounds.width / side,
          LitTokens.tintRadiusY * bounds.height / side,
          1,
        ),
      )
      ..multiply(Matrix4.translationValues(-x, -y, 0));
  }
}
