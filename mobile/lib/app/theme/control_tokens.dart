import 'dart:ui' show Color;

/// Sizes of the Mono controls (docs/design/mono, `studio/kit.css` and the
/// picked options in `studio/parts-css.js`). Each is defined once here.
abstract final class ControlTokens {
  /// The pill button (`.btn`) and its icon, also the icon of a chip.
  static const double buttonHeight = 50;
  static const double buttonPadding = 20;
  static const double smallIcon = 18;

  /// The bare icon button's icon.
  static const double icon = 24;

  /// The keyboard focus ring, and the outline and underline strokes.
  static const double focusWidth = 2;
  static const double stroke = 1.5;
  static const double underline = 2;
  static const double hairline = 1;

  /// A chip as drawn; its touch target is 48.
  static const double chipHeight = 44;
  static const double chipPadding = 16;

  /// How much dye (or ink) tints an unselected chip and a category tile.
  static const double chipTint = .16;

  /// The chip on the asking card: less ink, so it stays readable.
  static const double askPress = .12;

  /// The unchosen headline tab and the "of 7" of a step numeral: this much ink
  /// over the page. The drawing's 30% fails 3:1 for large text; 50% passes.
  static const double dimInk = .5;

  /// Gap between headline tabs, and between the toggle's two words.
  static const double tabGap = 14;
  static const double toggleGap = 12;

  /// The search field (`.find`).
  static const double searchHeight = 52;
  static const double searchGap = 10;
  static const double searchText = 20;

  /// The line text field's typed text (option 1).
  static const double fieldText = 22;

  /// Open list row (`.row`): height and the gap after the tile.
  static const double rowHeight = 68;
  static const double rowGap = 14;

  /// App tile (`.tile`, `.tile.lg`, `.tile.xs`) and its initial.
  static const double tile = 44;
  static const double tileLarge = 72;
  static const double tileSmall = 28;
  static const double tileText = 17;

  /// A large tile's corner, as a multiple of the normal one.
  static const double tileLargeRound = 1.6;

  /// A padded logo takes this share of its tile (`.tile.fit img`).
  static const double logoShare = .66;
  static const Color logoBackground = Color(0xFFFFFFFF);

  /// The tick box and the line that stands for "not ticked".
  static const double check = 26;

  /// Solid badge (`.bg`); counts above [badgeMax] read "99+".
  static const double badge = 20;
  static const double badgePadding = 6;
  static const double badgeText = 12;
  static const int badgeMax = 99;

  /// Section title and its plain total ("larger total" mix).
  static const double sectionTitle = 30;
  static const double sectionTotal = 20;

  /// The top bar's large title stops growing here, so it does not push the
  /// page off a small phone.
  static const double titleMaxScale = 1.5;

  /// Paise beside a large figure, as a share of its size (`.num small`).
  static const double paiseShare = .4;

  /// The step numeral.
  static const double numeral = 44;
}
