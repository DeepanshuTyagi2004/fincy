import 'package:flutter/animation.dart';

/// Motion tokens from docs/design/fincy-theme/MOTION.md §2.
abstract final class FincyDurations {
  static const Duration xs = Duration(milliseconds: 120);
  static const Duration s = Duration(milliseconds: 200);
  static const Duration m = Duration(milliseconds: 320);
  static const Duration l = Duration(milliseconds: 480);

  /// Bottom sheet rising on the spring curve, and leaving.
  static const Duration sheetOpen = Duration(milliseconds: 560);
  static const Duration sheetClose = Duration(milliseconds: 300);

  /// One dot-matrix dot popping in.
  static const Duration dotPop = Duration(milliseconds: 260);

  /// Full back-and-forth of the hero sculpture drift.
  static const Duration heroDrift = Duration(seconds: 20);

  /// The + chooser card entering and leaving.
  static const Duration chooserOpen = Duration(milliseconds: 560);
  static const Duration chooserClose = Duration(milliseconds: 200);

  /// Where the card's entrance ends and the action row starts, within
  /// [chooserOpen].
  static const Duration chooserCardEnd = Duration(milliseconds: 520);
  static const Duration chooserRowDelay = Duration(milliseconds: 40);

  /// Tab change fade-through: old screen out, new screen in.
  static const Duration tabOut = Duration(milliseconds: 90);
  static const Duration tabIn = Duration(milliseconds: 240);

  /// Nav indicator slide.
  static const Duration indicator = Duration(milliseconds: 520);
}

abstract final class FincyCurves {
  static const Cubic standard = Cubic(.2, 0, 0, 1);
  static const Cubic emphasized = Cubic(.05, .7, .1, 1);
  static const Cubic accelerate = Cubic(.3, 0, .8, .15);
  static const Cubic spring = Cubic(.32, .72, 0, 1);
  static const Cubic overshoot = Cubic(.34, 1.56, .64, 1);

  /// Symmetric ease for ambient back-and-forth loops (hero drift).
  static const Curve drift = Curves.easeInOut;
}

abstract final class FincyStagger {
  /// Delay between entering items on a screen.
  static const Duration item = Duration(milliseconds: 45);

  /// Delay between lit dots in a dot-matrix chart.
  static const Duration dot = Duration(milliseconds: 7);

  /// Pop-order gap between neighbouring bars in a chart: a bar's dots pop
  /// bottom to top, and the next bar starts this many dots later.
  static const int barColumnStride = 3;
}

/// Scale, distance and turn values for motion.
abstract final class FincyMotion {
  /// Press feedback scale.
  static const double pressScale = .96;

  /// Dots pop from this scale to full size.
  static const double dotStartScale = .2;

  /// Hero sculpture: zoom that hides the drift edges, and the drift distance
  /// as a fraction of the width (either side of centre).
  static const double heroZoom = 1.1;
  static const double heroDrift = .08;

  /// Drift controller value at rest (centre of the swing).
  static const double heroRest = .5;

  /// Chooser card starts at this scale.
  static const double chooserStartScale = .92;

  /// Fade-through scales: old screen shrinks to, new screen grows from.
  static const double tabOutScale = .985;
  static const double tabInScale = 1.015;

  /// An eighth of a turn (45 degrees): the + becomes a close mark.
  static const double plusCloseTurns = .125;
}
