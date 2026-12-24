/// First-run, sign-in and lock screens (docs/design/mono).
abstract final class FirstRunTokens {
  /// The share of the screen height the bottom action block may take before it
  /// scrolls on its own, so a tall block on a small screen never pushes the
  /// hero out of reach.
  static const double actionsMaxShare = .6;

  /// The most of the content's height each soft scroll edge may cover.
  static const double edgeFadeMaxShare = .5;

  /// Alpha of the quieter words, and of the rules, on a silk card.
  static const double silkSoft = .8;

  /// Welcome's example month: what had been spent by the end of each day, in
  /// paise. The last one is the total written above the chart.
  static const exampleMonthPaise = [
    130600, 390000, 520000, 840000, 910000, 1480000, 1650000, 2190000, //
    2475900,
  ];
  static const double exampleWave = 80;
  static const int exampleDays = 31;
  static const double silkLine = .2;

  /// The least heights of the silk cards: the code, the re-verify number and
  /// the permission promise.
  static const double codeCardHeight = 280;
  static const double reverifyCardHeight = 260;
  static const double promiseCardHeight = 240;

  /// The lock card's share of the screen's height.
  static const double lockCardShare = .66;

  /// The faint silk behind the sign-in headline.
  static const double backdropHeight = 320;
  static const double backdropOpacity = .3;

  /// Room left above the sign-in headline for the silk to show.
  static const double headlineDrop = 120;

  /// One cell of the six-digit code: the rule under its digit.
  static const double codeCellHeight = 48;
  static const double codeCellRule = 1.5;

  /// The large glyph of the lock, the envelope and the empty result.
  static const double bigGlyph = 88;
  static const double cardGlyph = 28;

  /// The rule between the envelope and the payment it becomes.
  static const double envelopeLine = 32;

  /// The clock of the notification preview.
  static const double clock = 72;

  /// Share of the screen's height above the broken line of a failed read.
  static const double brokenDrop = .2;

  /// The import's wave of bars, and the broken one of a stopped read.
  static const double readingWaveHeight = 96;
  static const int readingWaveBars = 40;
  static const int brokenBars = 26;
  static const int brokenDots = 12;
  static const double brokenDot = 3;

  /// The huge zero of "nothing found" and its ink strength.
  static const double zero = 200;
  static const double zeroInk = .12;

  /// The number column of a numbered step.
  static const double stepColumn = 40;
}
