/// Save more screen (mockup `save-more.html`): the savings gauge and the dot
/// ring round each tip's icon, both drawn with `DotArc`.
abstract final class SaveMoreTokens {
  /// Gauge: 104 dp box, 44 dots; the lit ones are the rate with the tips,
  /// the accent ones the rate now. The text sits inside [gaugeInner].
  static const int gaugeDots = 44;
  static const double gaugeRadius = 47;
  static const double gaugeInner = 70;

  /// Tip ring: 52 dp box, 24 dots lit by the tip's share of the total.
  static const int tipDots = 24;
  static const double tipRadius = 21;

  /// A rate is a whole percent; the gauge stops at the full circle.
  static const int percentMax = 100;

  /// Tips a Free user sees open; the rest sit behind Unlock (#97, #99).
  static const int freeTips = 3;

  /// Smallest height of the locked block, so one blurred row still reads as
  /// a card with the unlock button over it.
  static const double lockedMinHeight = 160;
}
