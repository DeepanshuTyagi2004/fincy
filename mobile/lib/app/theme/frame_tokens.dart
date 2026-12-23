import 'dart:ui' show Color;

/// Sizes of the Mono frames and notices (docs/design/mono: `studio/kit.css`,
/// `studio/templates.js` and the picked options in `studio/parts-css.js`).
abstract final class FrameTokens {
  /// Floating sheet (`c-sheet` 2): gap to the screen edges, corner, the share
  /// of the screen it may take, and the grab handle.
  /// Below this screen width the sheet's sides close up.
  static const double narrowWidth = 360;
  static const double sheetMargin = 10;
  static const double sheetRadius = 34;
  static const double sheetMaxShare = .88;
  static const double grabWidth = 36;
  static const double grabHeight = 4;
  static const double grabTop = 9;

  /// Dialog on a silk foot (`dlg-*` 2): gap to the edges and the silk left
  /// above the question.
  static const double dialogMargin = 8;
  static const double dialogRadius = 28;
  static const double dialogSilk = 96;

  /// Navigation bar (`c-nav` 4): the joined bar, the plus button and the line
  /// under the current tab.
  static const double navHeight = 56;
  static const double navGap = 10;
  static const double navLineWidth = 16;
  static const double navLineHeight = 2;
  static const double navLineBottom = 9;

  /// The share of the nav's own box over which the page fades in behind it.
  static const double navFade = .6;

  /// Loading wave (`c-loading` 1): bars, their width and gap, and one cycle.
  static const int waveBars = 22;
  static const double waveBarWidth = 2;
  static const double waveGap = 4;
  static const double waveHeight = 56;
  static const Duration wavePeriod = Duration(milliseconds: 1300);

  /// A bar's height at rest and at the low point, as a share of the wave.
  static const double waveLow = .2;
  static const double waveStill = .6;

  /// Spreads the bars over the cycle so neighbours are never in step.
  static const int waveScatter = 37;
  static const int waveSteps = 13;

  /// The small wave in the refresh pill and the line along the top while
  /// messages are read.
  static const double pillWaveHeight = 16;
  static const int pillWaveBars = 6;
  static const double readWaveHeight = 8;

  /// Faint bars for the part not read yet, this much ink.
  static const double readTrackAlpha = .2;

  /// Poster states (`st-*` 4): the big words, and the box height from which
  /// they are that big. Text scale stops growing them at [posterMaxScale].
  static const double posterSize = 60;
  static const double posterRoom = 520;
  static const double posterTracking = -.05;
  static const double posterMaxScale = 1.3;

  /// Snack bar (`c-snack` 2) and island (`note-sorted` 3).
  static const double snackPadY = 14;
  static const double snackPadX = 20;
  static const double islandRadius = 26;
  static const double islandTop = 4;

  /// Banners (`ban-*`): corner of the soft card and the strip's height.
  static const double bannerRadius = 20;
  static const double stripHeight = 56;

  /// Silk banner: silk left above the words.
  static const double bannerSilk = 26;

  /// Words on a bright dye (the strip).
  static const Color onDye = Color(0xFF140A04);

  /// Hint bubble (`c-hint` 1).
  static const double hintRadius = 14;
  static const double hintPadX = 14;
  static const double hintPadY = 9;
  static const double hintText = 14;
  static const double hintArrow = 12;

  /// How far the tail sticks out under the bubble.
  static const double hintTail = 6;
  static const double hintArrowStart = 24;
  static const double hintMaxWidth = 300;

  /// One swipe action panel (`c-swipe` 1).
  static const double swipePanel = 84;
}
