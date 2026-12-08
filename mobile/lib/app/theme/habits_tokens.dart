/// Your habits screen (#98): the heatmap grid, the after-salary dots and the
/// habit tiles.
abstract final class HabitsTokens {
  /// Heatmap: weekday rows, two-hour columns, and the strength levels above
  /// "none" (the engine's 7 x 12 grid from 06:00 IST).
  static const int heatRows = 7;
  static const int heatCols = 12;
  static const int heatLevels = 4;

  /// Width of the weekday label, and the widest a heatmap dot grows.
  static const double dayLabelWidth = 30;
  static const double heatDotMax = 24;

  /// Space on each side of a heatmap dot.
  static const double heatGap = 2;

  /// Accent strength of levels 1 to 3 (level 4 is the full accent).
  static const double level1 = .22;
  static const double level2 = .45;
  static const double level3 = .75;

  /// The peak callout's dot.
  static const double peakDot = 10;

  /// Hour of the first band, and hours per band.
  static const int firstBandHour = 6;
  static const int bandHours = 2;

  /// After salary: rows and columns of dots in a week, and the weeks shown.
  static const int weekRows = 10;
  static const int weekCols = 2;
  static const double weekStep = 8;
  static const double weekRadius = 3;

  /// Habit tile: dots in the bar, their pitch and radius.
  static const int tileDots = 10;
  static const double tileStep = 8;
  static const double tileRadius = 3;

  /// Patterns block: the answer buttons and the rows shown before View all.
  static const double answerSize = 44;
  static const int patternCap = 5;

  /// Percent maths.
  static const int percent = 100;
}
