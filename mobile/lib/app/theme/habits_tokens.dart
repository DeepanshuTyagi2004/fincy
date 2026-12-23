/// Your habits screen (#98): the heatmap grid and the salary weeks.
abstract final class HabitsTokens {
  static const int heatCols = 12;
  static const int heatLevels = 4;

  /// Width of the weekday label and of the row totals, and the space round a
  /// grid cell.
  static const double dayLabelWidth = 34;
  static const double totalWidth = 68;
  static const double heatGap = 2;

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
