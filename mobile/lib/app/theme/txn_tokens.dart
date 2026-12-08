/// Transaction rows (#101, `docs/design/home/transactions-colour-coded.html`)
/// and the Home week chart (#100, `docs/design/home/week-graph-a.html`).
abstract final class TxnTokens {
  /// Round tile, its icon and initial, the gap to the text and the row's
  /// minimum height.
  static const double tile = 54;
  static const double tileIcon = 20;

  /// A merchant logo glyph, padded inside the round tile.
  static const double tileLogo = 28;
  static const double tileGap = 14;
  static const double rowMinHeight = 76;

  /// Tile ring width, and the dash and gap of the "check this" ring.
  static const double ringWidth = 1;
  static const double dash = 4;
  static const double dashGap = 3;

  /// Tint fill and ring strength of a typed tile; the check ring is stronger.
  static const double fillAlpha = .12;
  static const double ringAlpha = .5;
  static const double checkRingAlpha = .7;

  /// Glow behind a brand-coloured tile.
  static const double glowAlpha = .25;
  static const double glowBlur = 18;

  /// Week chart: dots per column, rows, dot size, gap and column width.
  static const int weekCols = 2;
  static const int weekRows = 10;
  static const double weekDot = 7;
  static const double weekDotGap = 3;
  static const double weekColumnWidth = 40;

  /// Amount label above a column and the room above the chart for it.
  static const double weekLabelHeight = 14;
  static const double weekLabelGap = 6;
  static const double weekTopInset = 22;

  /// Day pill under a column.
  static const double weekPillMinWidth = 38;
  static const double weekPillHeight = 26;
  static const double weekPillGap = 4;

  /// Lit dots of an ordinary day, glow of the biggest day's top dot, and the
  /// dash and gap of the average line.
  static const double weekLitAlpha = .7;
  static const double weekGlowAlpha = .8;
  static const double weekGlowBlur = 8;
  static const double weekAvgDash = 4;
  static const double weekAvgGap = 3;
  static const double weekFutureAlpha = .5;

  /// Fill of the "vs last week" chip.
  static const double chipAlpha = .12;
}
