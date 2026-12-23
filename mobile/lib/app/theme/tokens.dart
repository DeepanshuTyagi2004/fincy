import 'dart:ui' show Offset, Size;

/// Spacing on the 4-point scale (UI_RULES.md §2). No other numbers in layouts.
abstract final class Space {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s48 = 48;

  /// Smallest touch target (UI_RULES.md §5).
  static const double minTarget = 48;

  /// Side margin of a screen's content (the prototype's `.pad`).
  static const double screen = 20;
}

/// Corner radii (docs/design/mono, `CORNERS` "Round").
abstract final class Radii {
  static const double hero = 28;

  /// Every card and sheet.
  static const double card = 28;

  /// Buttons, chips and other controls.
  static const double control = 24;
  static const double button = control;

  static const double tile = 12;
  static const double small = 12;

  /// Large enough to make any button or pill fully rounded.
  static const double pill = 999;
}

/// Fixed component sizes, each defined once.
abstract final class Sizes {
  /// Primary button height (the prototype's `.btn`).
  static const double button = 56;

  /// Round icon tile in a list row (`.tc`) and the icon inside it.
  static const double tile = 46;
  static const double tileIcon = 20;

  /// A UPI app's icon in the picker and in the Settings row.
  static const double upiIcon = 40;

  /// Widest the content gets on tablets and unfolded foldables.
  static const double maxContentWidth = 600;

  /// The + button in the nav bar.
  static const double fab = 56;

  /// Widest share of a list row the trailing amount takes before it scales down.
  static const double rowTrailingShare = .45;

  /// Text scale above which a list row puts its amount under the title.
  static const double rowStackScale = 1.3;

  /// Height of the empty-state card that stands in for a chart or a list.
  static const double emptyCardHeight = 280;

  /// Lines the payee name may take on the detail screen before ellipsis.
  static const int payeeMaxLines = 2;

  /// Spinner stroke width, and the spinner's own size on the import page.
  static const double spinnerStroke = 2;

  /// How far the chooser card and its action row rise while entering.
  static const double chooserCardRise = 48;
  static const double chooserActionsRise = 16;

  /// Pill and its icon (`.pill`).
  static const double pillHeight = 32;
  static const double pillIcon = 14;

  /// A third-party brand mark inside a button (the Google "G").
  static const double brandMark = 22;

  /// Large icon tile on the detail screen.
  static const double heroTile = 72;

  /// Dot matrix: pitch and dot radius for digits (amount display) and charts.
  static const double dotDigitStep = 8;
  static const double dotChartStep = 10;
  static const double dotRadius = 3;
  static const int dotChartRows = 8;
}

/// Card values: the raised shadow and the inner padding.
abstract final class LitTokens {
  /// The soft shadow under a raised card (a snackbar): ink at this alpha.
  static const double raisedShadowAlpha = .35;
  static const double raisedBlur = 16;
  static const Offset raisedOffset = Offset(0, 6);

  /// Inner padding of a box holding text: 20 across, 16 down (#80).
  static const double padX = Space.screen;
  static const double padY = Space.s16;
}

/// Opacities by role.
abstract final class Opacities {
  static const double disabled = .4;
  static const double scrim = .5;
}

/// "Your patterns" cards (#109, design B3): a dark gradient card with a soft
/// accent glow in its top-right corner, a lit icon tile, readouts, weekday
/// dots and two small buttons.
abstract final class PatternTokens {
  static const double radius = 22;

  /// The icon tile: size, corner and the accent fill and border strengths.
  static const double iconTile = 40;
  static const double iconSize = 20;
  static const double tileFill = .12;
  static const double tileBorder = .35;

  /// The tag and the readout labels (10 sp, spaced capitals) and the values.
  static const double tagSize = 10;
  static const double tagSpacing = 1.2;

  /// The visible size of the Not this circle and the Yes pill; both sit in a
  /// 48 dp touch target.
  static const double buttonSize = 32;
  static const double yesFill = .1;
  static const double yesBorder = .55;
  static const double closeIconSize = 14;

  /// The close icon on a linked payment row, a size above [closeIconSize].
  static const double memberCloseIconSize = 18;

  /// Linked payments (#112): the rule left of a group's member rows and the
  /// outline of a member's include box.
  static const double memberRule = 2;
  static const double memberCheckBorder = 1.5;

  /// Linked deck card (#116): height of each card edge peeking below the
  /// card, the width of a small deck card in the Home row, and how many lines
  /// its eyebrow may use.
  static const double deckEdgeHeight = 7;
  static const double miniDeckWidth = 176;
  static const int deckEyebrowLines = 2;

  /// The name column gets this share of a deck card's row; the net gets 1.
  static const int deckNameFlex = 2;
}

/// Text scale thresholds for layout changes.
abstract final class TextScaling {
  /// From this text scale on, side-by-side buttons stack so a long word such as
  /// "category" is never squeezed into half the width.
  static const double stackButtons = 1.25;
}

/// Where a chart's tappable slot is, for the screen-reader tap point.
abstract final class ChartSlots {
  /// The middle of the right edge.
  static Offset rightEdge(Size size) => size.centerRight(Offset.zero);
}

/// Section header: the widest share of the row a text action may take.
abstract final class SectionHeaderTokens {
  static const double actionShare = .45;
}

/// Scan to pay: how long a code that was just handled is ignored when the
/// camera sees it again.
abstract final class ScanTokens {
  static const Duration repeatWindow = Duration(seconds: 3);
}

/// Profile email section.
abstract final class EmailSectionTokens {
  /// How long the "could not confirm the revoke" snack stays.
  static const Duration unconfirmedSnack = Duration(seconds: 10);
}

/// Swipe down to dismiss a bottom sheet.
abstract final class SheetDrag {
  /// How far down, as a share of the sheet's height, a release dismisses it.
  static const double dismissFraction = 1 / 3;

  /// A downward fling faster than this dismisses at any distance (px/s).
  static const double dismissVelocity = 700;

  /// A fling dismisses only after the sheet was pulled at least this far, so a
  /// flick that merely reaches the top of a scrolled list does not.
  static const double minFlingPull = 16;
}
