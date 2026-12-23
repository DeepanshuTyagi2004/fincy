/// Sizes of the Premium screens (paywall, Trends, Recurring).
abstract final class PremiumTokens {
  /// The plan table: the line's name against each plan's value.
  static const int tableWhat = 5;
  static const int tableValue = 2;
  static const double spinnerStroke = 2.5;

  /// Monthly dot chart on Trends.
  static const int barRows = 6;
  static const double barStep = 24;
  static const double barRadius = 3.4;
  static const int months = 12;

  /// The small line of one category on Trends.
  static const double trendsSpark = 96;
}

/// Compare chips under the locked card ("Free shows 3 months").
abstract final class PremiumLockTokens {
  static const double previewRowGap = 12;
  static const double previewDot = 36;
  static const double previewLine = 10;
  static const List<int> trendsBars = [4, 3, 4, 5, 4, 3, 5, 4, 3, 4, 5, 6];
}
