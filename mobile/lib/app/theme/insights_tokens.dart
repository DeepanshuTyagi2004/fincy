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

  /// Least height of an entry tile, and of the picture inside it.
  static const double tileMinHeight = 168;
  static const double miniHeight = 52;

  /// The Compare tile's day columns: how many, the most dots in one and the
  /// dot pitch and radius (shared with the heatmap).
  static const int miniColumns = 8;
  static const int miniRows = 5;
  static const double miniStep = 7;
  static const double miniRadius = 2.5;

  /// Heatmap cell strengths by level, 1 (lightest) to 3, as opacities of the
  /// accent; a cell with no spend stays off.
  static const double heatLow = .35;
  static const double heatMid = .65;
  static const double heatHigh = 1;
  static const int heatLevels = 3;

  /// The habits badge.
  static const double badgeMin = 24;
}
