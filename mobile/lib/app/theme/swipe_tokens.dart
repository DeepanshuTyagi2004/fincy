import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

import 'fincy_motion.dart';
import 'tokens.dart';

/// The swipe card stack (#127, #129): when a drag counts as a swipe, how the
/// cards tilt and stack, and the previews and edge glow the drag reveals. Left stays calm (neutral `text2`), right is the
/// silver linked colour with an accent glow.
abstract final class SwipeTokens {
  /// Share of the card width a drag must pass to count as a swipe.
  static const double thresholdShare = .35;

  /// Fling speed (dp per second) that swipes even a short drag.
  static const double flingVelocity = 700;

  /// Tilt of the top card at the threshold, in degrees.
  static const double maxTiltDegrees = 12;

  /// The top card lifts this share of its sideways move (a slight arc).
  static const double arcShare = .08;

  /// The next card behind: scale, and how far lower it sits (dp), both easing
  /// to the top card's place as the top card moves away.
  static const double behindScale = .95;
  static const double behindDrop = 12;

  /// How far off the side a flown card goes, as a share of the card width.
  static const double flyShare = 1.4;

  /// A flight that starts from rest (a button, the controller, a short fling)
  /// begins gently and takes longer, so the card is seen leaving. A fast-out
  /// curve from rest would put it off screen in three frames.
  static const Duration restFlight = FincyDurations.l;
  static const Curve restFlightCurve = FincyCurves.standard;

  /// A release past the threshold while the finger was moving back toward
  /// rest: the card eases up from a stop (no fast-out start, which reads as a
  /// jump). A release moving the way the card goes is a `FlightCurve`.
  static const Duration dragFlight = FincyDurations.m;

  /// A fling carries on at the finger's speed; the flight is that distance at
  /// that speed, kept between these bounds.
  static const Duration minFlight = FincyDurations.xs;
  static const Duration maxFlight = FincyDurations.l;

  /// A flight that follows a release moving the same way is a `FlightCurve`
  /// that starts at the release speed and eases to a stop off screen. It
  /// would last [flightSpan] times distance / speed; the flight bounds clamp
  /// that, and the curve absorbs the clamp. Its start slope (the release
  /// speed in units of the average speed) stays within [flightMaxSlope], the
  /// most a monotonic curve with a zero end slope allows.
  static const double flightSpan = 2;
  static const double flightMaxSlope = 3;

  /// A card let go short of the threshold springs back from where it is,
  /// carrying the release velocity: critically damped, so it never swings
  /// past the rest place (the speed toward rest is capped at sqrt(stiffness)
  /// times the distance), and settling to within 1% in about 490 ms.
  static const double springStiffness = 180;
  static const double springDamping = 1;

  /// The height of a deck (`DeckHeight`) moves on a critically damped spring
  /// (mass 1), so it starts gently (4.5% of the change in the first 60 Hz
  /// frame, 1.2% at 120 Hz), never overshoots a target it set off for from
  /// rest, is within 1 dp of a 150 dp change after about 370 ms and settles
  /// by about [FincyDurations.l]. A new target mid-move carries the current
  /// height and speed on, so the motion never kinks or restarts.
  static const double deckStiffness = 400;
  static const double deckDamping = 1;

  /// Where the deck spring counts as settled and snaps to its target: within
  /// a tenth of a dp, below 1 dp per second.
  static const Tolerance deckSettle = Tolerance(distance: .1, velocity: 1);

  /// How far below a card its shadow reaches (the raised card's blur and
  /// offset), so a deck's box at rest does not cut it.
  static const double shadowReach = LitTokens.raisedBlur + 6;

  /// How far, in deck widths, a flying card may paint beyond the deck's
  /// sides and top while the deck's height animates (see `DeckHeight`).
  static const double clipReach = 3;

  /// Side previews in the space the card uncovers (#129): width as a share of
  /// the deck, ring size and border, icon size.
  static const double sideWidthShare = .46;
  static const double ringSize = 58;
  static const double ringBorder = 1.5;
  static const double iconSize = 24;

  /// Ring scale once the drag is past the threshold.
  static const double lockScale = 1.12;

  /// Share of the opacity left when that side is blocked, for the preview and
  /// for the edge glow.
  static const double blockedPreview = .35;
  static const double blockedGlow = .3;

  /// Ring fill and border alphas: right (silver) and left (neutral).
  static const double clubFillAlpha = .1;
  static const double clubLineAlpha = .3;
  static const double keepFillAlpha = .04;
  static const double keepLineAlpha = .14;

  /// The Club ring's glow, at rest and locked: alpha and blur.
  static const double ringGlowAlpha = .25;
  static const double ringGlowBlur = 22;
  static const double ringGlowLockedAlpha = .55;
  static const double ringGlowLockedBlur = 30;

  /// Edge glow: strip width, alpha at the edge and a little way in, and where
  /// that second colour sits (0-1 along the strip).
  static const double edgeWidth = 70;
  static const double edgeAccentAlpha = .45;
  static const double edgeSilverAlpha = .12;

  /// A little way in from the edge when the right tone is the accent.
  static const double edgeAccentMidAlpha = .12;

  static const double edgeGreyAlpha = .35;
  static const double edgeGreyMidAlpha = .08;
  static const double edgeMidStop = .35;

  /// How long the "blocked" hint stays under the card.
  static const Duration hintHold = Duration(milliseconds: 1800);
}
