import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

/// Motion tokens from docs/design/fincy-theme/MOTION.md §2.
abstract final class FincyDurations {
  static const Duration xs = Duration(milliseconds: 120);

  /// The shortest a "Try again" shows its running state, so a quick failure
  /// is still seen as a new attempt.
  static const Duration retryHold = Duration(milliseconds: 900);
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

  /// Amount count-up on the Home hero (MOTION.md §3, 700-1000 ms).
  static const Duration countUp = Duration(milliseconds: 900);

  /// Row to detail container transform and back.
  static const Duration containerOpen = Duration(milliseconds: 500);
  static const Duration containerClose = Duration(milliseconds: 420);

  /// Screen entrance: the fade and the move of one item.
  static const Duration entranceFade = Duration(milliseconds: 360);
  static const Duration entranceMove = Duration(milliseconds: 600);

  /// One step of the money ripple: each screen element pulses this much after
  /// the one before it (prototype `simulatePayment`).
  static const Duration rippleStep = Duration(milliseconds: 120);

  /// How long an element stays lit once the ripple reaches it.
  static const Duration rippleHold = Duration(milliseconds: 900);

  /// One half of a card flip: the turn to the edge, then the turn out.
  static const Duration flipHalf = Duration(milliseconds: 150);

  /// Nav indicator slide.
  static const Duration indicator = Duration(milliseconds: 520);
}

abstract final class FincyCurves {
  static const Cubic standard = Cubic(.2, 0, 0, 1);
  static const Cubic emphasized = Cubic(.05, .7, .1, 1);
  static const Cubic accelerate = Cubic(.3, 0, .8, .15);
  static const Cubic spring = Cubic(.32, .72, 0, 1);

  /// Exponential ease out: fast start, long settle (count-up).
  static const Cubic countUp = Cubic(.16, 1, .3, 1);
  static const Cubic overshoot = Cubic(.34, 1.56, .64, 1);

  /// Symmetric ease for ambient back-and-forth loops (hero drift).
  static const Curve drift = Curves.easeInOut;
}

abstract final class FincyStagger {
  /// Delay between entering items on a screen.
  static const Duration item = Duration(milliseconds: 45);

  /// Wait before the first item of a screen enters.
  static const Duration entranceLead = Duration(milliseconds: 40);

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

  /// Entering items rise this far (16 px).
  static const double entranceRise = 16;

  /// The detail content starts fading in this far into the container
  /// transform, once the box has mostly grown.
  static const double containerFadeStart = .35;

  /// Perspective of the card flip (the matrix entry that gives depth).
  static const double flipPerspective = .001;

  /// An eighth of a turn (45 degrees): the + becomes a close mark.
  static const double plusCloseTurns = .125;
}

/// The spring for every size that grows or shrinks with its content (a
/// deck's height, a section that appears or goes): critically damped (mass
/// 1), so it starts gently (4.5% of the change in the first 60 Hz frame,
/// 1.2% at 120 Hz), never overshoots a target it set off for from rest, is
/// within 1 dp of a 150 dp change after about 370 ms and settles by about
/// [FincyDurations.l]. A new target mid-move carries the current value and
/// speed on (see `springTo`), so the motion never kinks or restarts.
abstract final class FincySprings {
  static const double sizeStiffness = 400;
  static const double sizeDamping = 1;

  /// Settled, in dp: within a tenth of a dp, below 1 dp per second.
  static const Tolerance sizeSettle = Tolerance(distance: .1, velocity: 1);

  /// Settled, for a 0 to 1 share of a size (a section's reveal): within a
  /// thousandth of the size.
  static const Tolerance shareSettle = Tolerance(distance: .001, velocity: .01);
}
