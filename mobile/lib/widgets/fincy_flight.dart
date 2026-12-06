import 'package:flutter/material.dart';

import '../app/theme/rings_tokens.dart';

/// A shared element that flies between two screens (prototype `fly()`): a
/// [Hero] on the emphasized curve. Give the same id on both screens and
/// run the route for [FlightTokens.duration]. Under reduced motion the element
/// does not travel: it sits at its destination and fades in.
class FincyFlight extends StatelessWidget {
  /// A flight for [id]. The id is wrapped in a [FlightTag], so it never equals
  /// a plain string or another Hero's tag.
  FincyFlight.tag(Object id, {super.key, required this.child})
    : _tag = FlightTag(id);

  final FlightTag _tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Hero(
      tag: _tag,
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

/// The Hero tag of a [FincyFlight]: equal when the ids are equal, and never
/// equal to any other type.
@immutable
class FlightTag {
  const FlightTag(this.id);

  final Object id;

  @override
  bool operator ==(Object other) => other is FlightTag && other.id == id;

  @override
  int get hashCode => Object.hash(FlightTag, id);

  @override
  String toString() => 'FlightTag($id)';
}
