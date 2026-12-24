import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/tokens.dart';

/// A page whose box grows from [origin] (the tapped row, in screen
/// coordinates) to the full screen, then fades its content in; going back
/// shrinks it into the row again (MOTION.md §3: 500 ms emphasized, back
/// 420 ms). Without an [origin] the page fades in. With [reduced] motion it
/// appears at once.
CustomTransitionPage<void> containerTransformPage({
  required LocalKey key,
  required Widget child,
  Rect? origin,
  bool reduced = false,
}) => CustomTransitionPage<void>(
  key: key,
  child: child,
  transitionDuration: reduced ? Duration.zero : FincyDurations.containerOpen,
  reverseTransitionDuration: reduced
      ? Duration.zero
      : FincyDurations.containerClose,
  transitionsBuilder: (context, animation, secondary, child) =>
      ContainerTransform(animation: animation, origin: origin, child: child),
);

/// [child], a page, growing from [origin] to its full size as [animation] runs.
class ContainerTransform extends StatelessWidget {
  const ContainerTransform({
    super.key,
    required this.animation,
    required this.origin,
    required this.child,
  });

  final Animation<double> animation;
  final Rect? origin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Read here, not when the page is built, so a change mid-transition counts.
    // Arrived: the plain page, with nothing drawn or clipped round it.
    if (animation.isCompleted || MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    // Driven curves hold no listeners, so nothing needs disposing.
    final grow = animation.drive(CurveTween(curve: FincyCurves.emphasized));
    final from = origin;
    if (from == null) {
      return FadeTransition(
        opacity: animation.drive(CurveTween(curve: FincyCurves.standard)),
        child: child,
      );
    }
    final fade = animation.drive(
      CurveTween(
        curve: Interval(
          FincyMotion.containerFadeStart,
          1,
          curve: FincyCurves.standard,
        ),
      ),
    );
    final colors = context.fincyColors;
    return LayoutBuilder(
      builder: (context, box) {
        final full = Offset.zero & box.biggest;
        return AnimatedBuilder(
          animation: grow,
          builder: (context, _) => Stack(
            children: [
              Positioned.fromRect(
                rect: Rect.lerp(from, full, grow.value)!,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    lerpDouble(Radii.small, 0, grow.value)!,
                  ),
                  child: ColoredBox(
                    color: colors.bg,
                    child: FadeTransition(
                      opacity: fade,
                      // The page keeps its full size and is revealed by the
                      // growing box, so it never reflows mid-transition.
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        minWidth: full.width,
                        maxWidth: full.width,
                        minHeight: full.height,
                        maxHeight: full.height,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
