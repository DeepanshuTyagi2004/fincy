import 'package:flutter/animation.dart';

import 'fincy_motion.dart';

/// Rings (prototype `rings()`, `.rg`): dashed concentric rings with one
/// travelling node each.
abstract final class RingTokens {
  /// Ring k of n has a diameter of `size * (base + step * k / n)`.
  static const double base = .4;
  static const double step = .6;

  /// The two ring counts the design uses.
  static const int minCount = 2;
  static const int maxCount = 3;

  /// Ring 1 turns 7 times and ring 2 turns back 5 times in one [cycle]: 60 s
  /// and 84 s per turn (the prototype's `rg-spin`), on one controller.
  static const Duration cycle = Duration(seconds: 420);
  static const int forwardTurns = 7;
  static const int reverseTurns = 5;

  /// Rings k > 1 start their node at `k * 97` degrees.
  static const double nodeStartDegrees = 97;
  static const double fullTurnDegrees = 360;

  static const double lineWidth = 1;
  static const double dash = 3;
  static const double gap = 3;
  static const double nodeRadius = 3.5;
  static const double nodeGlowSigma = 4;

  /// Node glow strength, and the dark-theme-safe line strength.
  static const double nodeGlowAlpha = .6;
  static const double half = .5;
}

/// The glass satellite chip (prototype `.sat`).
abstract final class SatelliteTokens {
  static const double leadingGap = 6;
  static const double padStart = 6;
  static const double padEnd = 10;
  static const double padY = 5;
}

/// Dot arc (prototype `dotArc()`, `.darc`).
abstract final class DotArcTokens {
  static const double defaultRadius = 60;
  static const double dotRadius = 2.5;

  /// The box is the circle's diameter plus this margin.
  static const double margin = 10;
}

/// Locked card (prototype `.lk`).
abstract final class LockTokens {
  static const double previewBlur = 7;
  static const double previewOpacity = .85;
  static const double veilAlpha = .55;
  static const double minHeight = 340;
  static const double ringSize = 104;
  static const double previewStep = 14;
  static const double previewDotRadius = 3.4;
  static const List<int> previewBars = [3, 5, 4, 6, 5, 7, 4, 6, 8, 5];
}

/// Full-screen gate (prototype `.gate`).
abstract final class GateTokens {
  /// The accent glow's centre (50% across, 38% down) and reach.
  static const double glowY = -.24;
  static const double glowRadius = .62;
  static const double glowAlpha = .16;
}

/// Hero flights between screens (prototype `fly()`, MOTION.md).
abstract final class FlightTokens {
  static const Duration duration = FincyDurations.l;
  static const Curve curve = FincyCurves.emphasized;
}

/// Compare screen (docs/design/insights/compare.html): two dot rings around
/// the change, day-by-day dot columns and category dot meters.
abstract final class CompareTokens {
  /// Outer ring (this period, lit to its share of the earlier one) and inner
  /// ring (the earlier period, full), radius and dot count.
  static const double outerRadius = 118;
  static const int outerDots = 84;
  static const double innerRadius = 100;
  static const int innerDots = 70;

  /// The change as dot digits.
  static const double percentStep = 6;
  static const double percentRadius = 2.3;
  static const double percentMaxWidth = 150;

  /// Day-by-day columns: rows of dots, dot pitch and radius, least column
  /// width (more days than fit scroll sideways).
  static const int dayRows = 8;
  static const double dayStep = 9;
  static const double dayRadius = 3;
  static const double dayColumnMin = 28;

  /// Category meter: dots across, radius, and the painted height.
  static const int meterDots = 20;
  static const double meterRadius = 3;
  static const double meterHeight = 8;

  /// Least height of a category row, and the legend dot under the ring.
  static const double rowMinHeight = 64;
  static const double legendDot = 8;

  /// Years the custom range picker reaches back.
  static const int pickerYears = 5;
}
