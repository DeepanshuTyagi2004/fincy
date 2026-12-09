/// Insights home: pace pill, top spends and the three entry tiles (#98).
abstract final class InsightsTokens {
  /// The pace forecast shows from this day of the month; before it a few
  /// payments would make the guess swing wildly.
  static const int forecastFromDay = 4;

  /// Top spends rows on the home.
  static const int topSpendsLimit = 5;

  /// Dots of the Save more ring and its radius.
  static const int saveRingDots = 28;
  static const double saveRingRadius = 36;
  static const int percentMax = 100;

  /// Least height of the dot picture on an entry tile (about half of it).
  static const double pictureHeight = 96;

  /// The Compare tile's day columns: how many and the most dots in one.
  static const int miniColumns = 8;
  static const int miniRows = 5;

  /// Dot radius as a share of the dot pitch; the pitch itself comes from
  /// the picture size (shared by Compare and the heatmap).
  static const double dotRadiusRatio = 2.5 / 7;

  /// Heatmap cell strengths by level, 1 (lightest) to 3, as opacities of the
  /// accent; a cell with no spend stays off.
  static const double heatLow = .35;
  static const double heatMid = .65;
  static const double heatHigh = 1;
  static const int heatLevels = 3;
}
