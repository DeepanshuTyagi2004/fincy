/// Your habits screen (#98): the heatmap grid and the after-salary dots.
abstract final class HabitsTokens {
  /// Heatmap: weekday rows, two-hour columns, and the strength levels above
  /// "none" (the engine's 7 x 12 grid from 06:00 IST).
  static const int heatRows = 7;
  static const int heatCols = 12;
  static const int heatLevels = 4;

  /// Width of the weekday label and of the row totals, and the space round a
  /// grid cell.
  static const double dayLabelWidth = 34;
  static const double totalWidth = 68;
  static const double heatGap = 2;

  /// The month calendar's widest heat dot and its peak dot.
  static const double heatDotMax = 24;
  static const double peakDot = 10;

  /// Strength of levels 1 to 3 over the page; level 4 is as level 3, so the
  /// figure on it still reads.
  static const double level1 = .18;
  static const double level2 = .3;
  static const double level3 = .45;

  /// Hour of the first band, and hours per band.
  static const int firstBandHour = 6;
  static const int bandHours = 2;

  /// Percent maths.
  static const int percent = 100;
}
