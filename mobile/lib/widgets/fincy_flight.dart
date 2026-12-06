import 'package:flutter/material.dart';

import '../app/theme/rings_tokens.dart';

/// A shared element that flies between two screens (prototype `fly()`): a
/// [Hero] on the emphasized curve. Give the same [tag] on both screens and
/// run the route for [FlightTokens.duration]. Under reduced motion the element
/// does not travel: it sits at its destination and fades in.
class FincyFlight extends StatelessWidget {
  const FincyFlight(this.tag, {super.key, required this.child});

  final Object tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Hero(
      tag: tag,
      createRectTween: (begin, end) => reduced
          ? RectTween(begin: end, end: end)
          : _EmphasizedRectTween(begin, end),
      flightShuttleBuilder: (_, animation, _, _, to) {
        final target = (to.widget as Hero).child;
        return reduced
            ? FadeTransition(opacity: animation, child: target)
            : target;
      },
      child: child,
    );
  }
}

class _EmphasizedRectTween extends RectTween {
  _EmphasizedRectTween(Rect? begin, Rect? end) : super(begin: begin, end: end);

  @override
  Rect? lerp(double t) => super.lerp(FlightTokens.curve.transform(t));
}
