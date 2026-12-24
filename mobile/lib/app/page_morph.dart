import 'package:flutter/cupertino.dart' show CupertinoRouteTransitionMixin;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../widgets/container_transform.dart';
import 'theme/fincy_motion.dart';

/// Remembers the box of the control touched last, for [PageMorph] to grow the
/// next page from. Wraps the whole app.
class TapOrigin extends StatelessWidget {
  const TapOrigin({super.key, required this.child});

  final Widget child;

  static Rect? _last;

  /// In screen coordinates; null when the last touch was on no control.
  static Rect? get last => _last;

  static void _down(PointerDownEvent event) {
    final hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hit, event.position, event.viewId);
    _last = null;
    for (final entry in hit.path) {
      final target = entry.target;
      // The innermost gesture detector: the row, card or button itself.
      if (target is! RenderPointerListener) continue;
      final box = MatrixUtils.transformRect(
        target.getTransformTo(null),
        Offset.zero & target.size,
      );
      // A list or the page behind it is no control.
      if (box.height < FincyMotion.originMaxHeight) _last = box;
      return;
    }
  }

  @override
  Widget build(BuildContext context) =>
      Listener(onPointerDown: _down, child: child);
}

/// Every page change: the page grows out of what was tapped and shrinks back
/// into it; with nothing tapped it fades. The swipe back from the edge stays
/// on iOS, where the page follows the finger.
class PageMorph extends PageTransitionsBuilder {
  const PageMorph({this.swipeBack = false});

  final bool swipeBack;

  static final _origins = Expando<_Origin>();

  @override
  Duration get transitionDuration => FincyDurations.containerOpen;

  @override
  Duration get reverseTransitionDuration => FincyDurations.containerClose;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final origin = (_origins[route] ??= _Origin(TapOrigin.last)).rect;
    if (!swipeBack) {
      return ContainerTransform(
        animation: animation,
        origin: origin,
        child: child,
      );
    }
    final swiping = route.popGestureInProgress;
    return CupertinoRouteTransitionMixin.buildPageTransitions<T>(
      route,
      context,
      swiping ? animation : kAlwaysCompleteAnimation,
      kAlwaysDismissedAnimation,
      ContainerTransform(
        animation: swiping ? kAlwaysCompleteAnimation : animation,
        origin: origin,
        child: child,
      ),
    );
  }
}

/// A route's origin, kept even when there is none.
class _Origin {
  const _Origin(this.rect);

  final Rect? rect;
}
