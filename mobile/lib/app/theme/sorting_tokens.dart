/// The Just paid cards (Home and Full view): the guess block, the answer
/// pills, the compact category back and the section.
abstract final class SortingTokens {
  /// Visual height of an answer pill, and its touch target.
  static const double pillHeight = 36;
  static const double touchHeight = 48;

  /// Answer pill height in the Full view.
  static const double fullPillHeight = 48;

  /// Pill padding (icon side, text side) and the icon in it.
  static const double pillPadStart = 10;
  static const double pillPadEnd = 14;
  static const double pillIcon = 18;

  /// The lit accent circle of the guess, and its icon (Home, then Full view).
  static const double guessCircle = 40;
  static const double guessIcon = 20;
  static const double guessCircleLarge = 46;
  static const double guessIconLarge = 22;

  /// Accent fill, circle ring and "Yes" ring strength.
  static const double accentFillAlpha = .12;
  static const double circleLineAlpha = .35;
  static const double yesLineAlpha = .5;

  /// Letter spacing of the small uppercase tag.
  static const double tagSpacing = 1.2;

  /// Gap between the circle and the text, and between pills (Home, Full view).
  static const double guessGap = 12;
  static const double pillGap = 8;
  static const double fullPillGap = 12;

  /// Category chip (compact back and Full view): height and radius.
  static const double chipHeight = 44;
  static const double chipRadius = 14;
  static const double chipIcon = 20;

  /// Compact back: search field height and the switch row's minimum height.
  static const double searchHeight = 46;
  static const double switchRowHeight = 40;

  /// Gap between the Home cards' text lines.
  static const double lineGap = 4;

  /// Text scale from which the Full view front scrolls as one piece.
  static const double bigText = 1.5;

  /// Home front, one row or stacked: the Change + Yes pills are about
  /// [pillsFixed] + [pillsPerScale] x the text scale wide (measured), and the
  /// guess beside them needs at least [guessMinWidth], or the pills drop
  /// under it.
  static const double pillsFixed = 79;

  /// Width of three compact pills (with Split) over two.
  static const threePillShare = 1.5;
  static const double pillsPerScale = 135;
  static const double guessMinWidth = 96;

  /// Home deck: height at normal text (the tall compact back, plus the hint
  /// line under the card), and the text scale it stops growing at; the card
  /// scrolls past that.
  static const double homeDeckHeight = 430;
  static const double homeDeckMaxScale = 1.3;

  /// Home section: gap under the header, and the icon of "Full view".
  static const double sectionGap = 4;
  static const double fullViewIcon = 16;
}
