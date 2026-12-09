/// The swipe card stack (#127): when a drag counts as a swipe, how the cards
/// tilt, stack and stamp. Left stays calm (neutral `text2`), right is the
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

  /// Colour wash over the card at the threshold.
  static const double tintAlpha = .18;

  /// The stamp: tilt in degrees, outline width, glow blur and glow alpha, and
  /// the share of the opacity left when that side is blocked.
  static const double stampTiltDegrees = 8;
  static const double stampBorder = 2;
  static const double stampGlowBlur = 16;
  static const double stampGlowAlpha = .45;
  static const double stampBlocked = .35;

  /// Widest a stamp grows, as a share of the card width.
  static const double stampMaxWidthShare = .6;

  /// How long the "blocked" hint stays under the card.
  static const Duration hintHold = Duration(milliseconds: 1800);
}
