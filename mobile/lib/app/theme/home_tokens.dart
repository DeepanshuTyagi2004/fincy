import 'tokens.dart';

/// Sizes for the Insights category breakdown and the Add screen (Home area).
abstract final class InsightsTokens {
  /// Outer diameter and stroke of the category ring.
  static const double ringSize = 184;
  static const double ringStroke = 22;

  /// Gap between two ring segments, in radians.
  static const double ringGap = .05;

  /// Most slices drawn; the rest join "Other".
  static const int maxSlices = 6;

  /// Opacity of the first non-selected slice and how much each next one fades.
  static const double sliceAlphaFirst = .7;
  static const double sliceAlphaStep = .1;
  static const double sliceAlphaFloor = .25;

  /// Colour swatch beside a row.
  static const double swatch = 10;

  /// The ring's centre figure.
  static const double ringInnerShare = .6;
}

abstract final class AddTokens {
  /// A keypad key's height and the category chip's height.
  static const double keyHeight = 64;
  static const double chipHeight = 40;

  /// The caret after the amount.
  static const double caretWidth = 2;
  static const double caretHeight = 56;

  /// Most digits of rupees the amount takes (below the 64-bit paise limit).
  static const int maxRupeeDigits = 9;
}

abstract final class ShellTokens {
  /// How far a snackbar floats above the bottom inset: clear of the floating
  /// nav bar (its height and padding) and of a screen's pinned bottom buttons.
  static const double snackLift = Sizes.navBarMinHeight + Space.s32;
}
