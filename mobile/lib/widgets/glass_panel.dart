import 'dart:ui';

import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';

/// [blur] is a live frosted panel. [solid] is the fallback with no blur, for
/// screens that already hold two live blurs (MOTION.md §4) or devices that
/// cannot keep 60 fps.
enum GlassKind { blur, solid }

/// A frosted glass panel: blur, fill, 1 px line and inner top highlight. Only
/// [GlassKind.solid] casts a soft shadow: Flutter paints a shadow under the
/// whole box, so on translucent blur glass it would show through. Use at most two live [GlassKind.blur] layers per screen.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.kind = GlassKind.blur,
    this.radius = Radii.card,
    this.padding = EdgeInsets.zero,
    this.fill,
  });

  final Widget child;
  final GlassKind kind;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// Replaces the kind's default fill (the nav bar's own glass tint).
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shape = BorderRadius.circular(radius);
    final paint =
        fill ??
        (kind == GlassKind.blur
            ? colors.glass
            : colors.surface.withValues(alpha: Opacities.solidGlass));

    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: paint,
        borderRadius: shape,
        border: Border.all(color: colors.glassLine),
      ),
      child: Stack(
        children: [
          Padding(padding: padding, child: child),
          // The inner top highlight of the CSS `inset 0 1px 0 glass-hi`,
          // clipped to the rounded shape so it never pokes out of a corner.
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: shape,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: double.infinity,
                    height: 1,
                    child: ColoredBox(color: colors.glassHi),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (kind == GlassKind.blur) {
      return ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: GlassTokens.blurSigma,
            sigmaY: GlassTokens.blurSigma,
          ),
          child: panel,
        ),
      );
    }

    // Flutter paints a shadow under the whole box, so it would show through
    // translucent glass; only the near-opaque solid fallback casts one.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: colors.ink.withValues(
              alpha: dark ? Opacities.shadowDark : Opacities.shadowLight,
            ),
            blurRadius: GlassTokens.shadowBlur,
            offset: const Offset(0, GlassTokens.shadowOffsetY),
          ),
        ],
      ),
      child: panel,
    );
  }
}
