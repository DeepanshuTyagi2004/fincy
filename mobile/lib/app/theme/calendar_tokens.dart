/// The month calendar (#106): the Home card and the full-screen page.
abstract final class CalendarTokens {
  /// A day's dot as a share of its cell on the Home card, and the ring round
  /// today's dot.
  static const double dotShare = .62;
  static const double ringWidth = 1.5;

  /// Opacity of the dot and the date of a day still to come.
  static const double futureAlpha = .35;

  /// Space inside a Home card cell, and under the weekday labels.
  static const double cardGap = 2;
  static const double headerGap = 4;

  /// Full-screen cell: width over height, the space inside it, the dot's
  /// share of the cell width and the ring round the chosen day.
  static const double pageCellAspect = .78;
  static const double pageCellPad = 2;
  static const double pageDotShare = .5;
  static const double selectedRingWidth = 1.5;

  /// How many months back the page can swipe.
  static const int monthsBack = 120;
}
