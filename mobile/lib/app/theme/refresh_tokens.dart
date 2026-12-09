/// The two-stage pull to refresh (#123, #124): distances, resistance and the
/// wave drawn in the space the pull opens above the page.
abstract final class RefreshTokens {
  /// Pull distance that arms a quick check, and the one that arms a full
  /// re-read.
  static const double stage1 = 80;
  static const double stage2 = 170;

  /// Furthest the page can be pulled down.
  static const double maxPull = 230;

  /// Share of the finger movement past [stage2] that still moves the page.
  static const double resistance = .35;

  /// Wave amplitude: at rest, and how much it grows over a full pull to
  /// [stage2] before and after the full re-read is armed.
  static const double ampBase = 1.5;
  static const double ampGrowQuick = 4;
  static const double ampGrowHard = 6;

  /// The wave never swings more than [ampShare] of the opened space minus
  /// [ampInset], so it stays inside that space.
  static const double ampInset = 14;
  static const double ampShare = .5;

  /// Waves across the width for the quick and the full stage.
  static const double wavesQuick = 2;
  static const double wavesHard = 3;

  /// Height of the box the wave is drawn in, and the wave's resting line
  /// from the bottom of that box.
  static const double waveBox = 40;
  static const double waveBaseline = 20;

  /// Gap between the wave's resting line and the text above it.
  static const double textGap = 10;

  /// Horizontal step of the polyline.
  static const double waveStep = 6;

  /// Line and glow thickness; glow blur and opacity for each stage.
  static const double lineWidth = 1.5;
  static const double glowWidthQuick = 4;
  static const double glowWidthHard = 6;
  static const double glowSigma = 2.4;
  static const double glowAlphaQuick = .27;
  static const double glowAlphaHard = .45;

  /// The line fades in over this much pull.
  static const double lineFadeIn = 40;

  /// Text fades in after [textFadeStart] over [textFadeSpan] of pull.
  static const double textFadeStart = 48;
  static const double textFadeSpan = 24;

  /// One full flow cycle of the wave while pulling.
  static const Duration flow = Duration(milliseconds: 4200);

  /// The page springing back up after release.
  static const Duration back = Duration(milliseconds: 320);

  /// The hard-refresh pill (#126): the surface is the card surface at
  /// [pillSurfaceAlpha], the rim and the soft glow are the accent.
  static const double pillSurfaceAlpha = .95;
  static const double pillRimAlpha = .4;
  static const double pillRim = 1;
  static const double pillGlowAlpha = .25;
  static const double pillGlowBlur = 18;

  /// Padding inside the pill: top and bottom, the side next to the dot, and
  /// the far side.
  static const double pillPadV = 9;
  static const double pillPadDot = 12;
  static const double pillPadEnd = 16;

  /// The dot and its glow, and the gap from the dot to the text.
  static const double pillDot = 9;
  static const double pillDotGlowAlpha = .9;
  static const double pillDotGlowBlur = 8;
  static const double pillDotGap = 10;

  /// The dot pulses between full opacity and [pillDotDim]; one way takes
  /// [pillPulseHalf].
  static const double pillDotDim = .35;
  static const Duration pillPulseHalf = Duration(milliseconds: 500);

  /// Fraction of its own height the pill slides down from while it fades in.
  static const double pillSlide = .4;

  /// How long the "already done" pill stays, and the longest the
  /// "re-reading" pill stays if the reads never report an end.
  static const Duration pillDoneHold = Duration(milliseconds: 2500);
  static const Duration pillSafety = Duration(seconds: 90);
}
