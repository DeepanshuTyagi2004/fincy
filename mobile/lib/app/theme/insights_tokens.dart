/// Insights home: pace pill, top spends and the three entry tiles (#98).
abstract final class InsightsTokens {
  /// Lines a long row title may take.
  static const int titleLines = 5;

  /// The pace forecast shows from this day of the month; before it a few
  /// payments would make the guess swing wildly.
  static const int forecastFromDay = 4;

  /// Top spends rows on the home.
  static const int topSpendsLimit = 5;

  static const int percentMax = 100;

  /// Years the Compare screen's custom range picker reaches back.
  static const int comparePickerYears = 5;

  /// The Look closer cards: their picture's height, the size of their number,
  /// and the text scale past which the two columns stack.
  static const double glimpseChart = 84;
  static const double glimpseNumber = 24;
  static const double glimpseStackScale = 1.4;

  /// The two running totals of the Compare card.
  static const double glimpseLine = 2.5;
  static const double glimpsePastLine = 1.5;
  static const double glimpseDash = 3;

  /// Corner of a cell of the habits card's picture.
  static const double glimpseCell = 3;

  /// Day numbers under the month wave: every week, and none this close to
  /// today's own label.
  static const int waveTickStep = 7;
  static const int waveTickClear = 3;

  /// Payments shown on a category's page before "All n".
  static const int categoryPayments = 6;
}
