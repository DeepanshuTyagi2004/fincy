/// The month calendar (#106): the Home card and the full-screen page.
abstract final class CalendarTokens {
  /// The ring round today's dot. The Home card's dot size and spacing are the
  /// habits heatmap's (`HabitsTokens.heatDotMax`, `heatGap`).
  static const double ringWidth = 1.5;

  /// Opacity of the dot and the date of a day still to come.
  static const double futureAlpha = .35;

  /// Space under the weekday labels.
  static const double headerGap = 4;

  /// Full-screen cell: width over height, the space inside it, the dot's
  /// share of the cell width and the ring round the chosen day.
  static const double pageCellAspect = .78;
  static const double pageCellPad = 2;
  static const double pageDotShare = .5;

  /// Home card week rows: the date-span label's and the week total's width.
  static const double weekLabelWidth = 44;
  static const double weekTotalWidth = 56;

  /// How many months back the page can swipe.
  static const int monthsBack = 120;

  /// Split date picker: the dot that marks the payment's day.
  static const double pickerDot = 6;
}
