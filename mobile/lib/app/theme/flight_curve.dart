import 'package:flutter/animation.dart';

import 'swipe_tokens.dart';

/// A cubic Hermite curve from 0 to 1 that leaves 0 with slope [start] and
/// reaches 1 with slope 0: a card released at some speed carries on at that
/// speed, then eases to a stop. [start] is the release speed times the
/// flight's time over its distance; it is kept within
/// `SwipeTokens.flightMaxSlope`, which keeps the curve rising (never past 1).
class FlightCurve extends Curve {
  FlightCurve(double start)
    : start = start.clamp(0, SwipeTokens.flightMaxSlope).toDouble();

  /// The slope at 0, in whole trips per whole flight time.
  final double start;

  @override
  double transformInternal(double t) =>
      start * (t * t * t - 2 * t * t + t) + (-2 * t * t * t + 3 * t * t);
}
