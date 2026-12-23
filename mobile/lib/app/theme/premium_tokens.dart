/// Sizes of the Premium screens (paywall, Trends, Recurring).
abstract final class PremiumTokens {
  /// The plan table: the line's name against each plan's value.
  static const int tableWhat = 5;
  static const int tableValue = 2;

  static const double paywallRings = 168;
  static const double paywallOrb = 64;

  /// Wide enough that the "Last 12 months" caption sits inside the inner
  /// ring ([trendsCentre]) instead of crossing it.
  static const double trendsRings = 208;
  static const double trendsCentre = 128;
  static const double recurringRings = 240;

  /// Paywall satellites on the outer ring. At 50 degrees the wide "Unlimited
  /// splits" chip clears the orb (at 70 it covered the orb's edge).
  static const double satelliteAngle = 300;
  static const double splitsSatelliteAngle = 50;
  static const double spinnerStroke = 2.5;

  static const int maxSatellites = 5;
  static const int satelliteRing = 3;

  /// Plan option radio and its border.
  static const double radio = 24;
  static const double radioDot = 10;
  static const double radioBorder = 2;

  /// Monthly dot chart on Trends.
  static const int barRows = 6;
  static const double barStep = 24;
  static const double barRadius = 3.4;
  static const int months = 12;

  /// The small line of one category on Trends.
  static const double trendsSpark = 96;

  /// Cash-flow proportion dots (prototype `dmRow`).
  static const int flowDots = 24;
  static const double flowStep = 13;
  static const double flowRadius = 3.6;
}

/// Compare chips under the locked card ("Free shows 3 months").
abstract final class PremiumLockTokens {
  static const double chipRadius = 16;
  static const double previewRowGap = 12;
  static const double previewDot = 36;
  static const double previewLine = 10;
  static const List<int> trendsBars = [4, 3, 4, 5, 4, 3, 5, 4, 3, 4, 5, 6];
}
