import 'package:flutter/animation.dart';

/// Motion tokens from docs/design/fincy-theme/MOTION.md §2.
abstract final class FincyDurations {
  static const Duration xs = Duration(milliseconds: 120);
  static const Duration s = Duration(milliseconds: 200);
  static const Duration m = Duration(milliseconds: 320);
  static const Duration l = Duration(milliseconds: 480);
}

abstract final class FincyCurves {
  static const Cubic standard = Cubic(.2, 0, 0, 1);
  static const Cubic emphasized = Cubic(.05, .7, .1, 1);
  static const Cubic accelerate = Cubic(.3, 0, .8, .15);
  static const Cubic spring = Cubic(.32, .72, 0, 1);
  static const Cubic overshoot = Cubic(.34, 1.56, .64, 1);
}

abstract final class FincyStagger {
  /// Delay between entering items on a screen.
  static const Duration item = Duration(milliseconds: 45);

  /// Delay between lit dots in a dot-matrix chart.
  static const Duration dot = Duration(milliseconds: 7);
}
