import 'package:flutter/painting.dart';

import 'tokens.dart';

/// Sizes for the Insights category breakdown and the Add screen (Home area).
abstract final class InsightsTokens {
  /// Most slices drawn; the rest join "Other".
  static const int maxSlices = 6;

  /// The pie cluster is drawn at the prototype's size, 318 by 306, and scaled
  /// down to narrower cards (never up). The sizes below are at that width.
  static const double pieDesignWidth = 318;
  static const double pieDesignHeight = 306;

  /// A pie's radius is this times the square root of its share of the month,
  /// and never below [pieMinRadius] so its labels fit.
  static const double pieRadiusPerRoot = 102;
  static const double pieMinRadius = 24;

  /// The two rows of the dot ring, measured out from the pie's edge, and the
  /// dot radius. The rows sit [pieDotSpacing] dot diameters apart, centre to
  /// centre, so dots of the two rows never touch.
  static const double pieRingInner = 7;
  static const double pieRingOuter = 14;
  static const double pieDot = 2.3;

  /// Least centre-to-centre distance between two dots, in dot diameters:
  /// one diameter plus a half-diameter gap.
  static const double pieDotSpacing = 1.5;

  /// Clear space between the outer dots of two neighbouring pies, in dp at
  /// any scale, so no two rings touch.
  static const double pieClearGap = 10;

  /// Pies at least this big also show the category icon and the amount.
  static const double pieFullRadius = 42;

  /// Labels keep this far in from a pie's edge, side to side and top to
  /// bottom.
  static const double pieLabelInset = 10;

  /// Lines a pie's name may wrap to.
  static const int pieLabelLines = 2;

  /// The icon chip in a big pie, and its glyph.
  static const double pieIcon = 28;
  static const double pieIconGlyph = 15;
  static const double pieIconGap = 3;

  /// How much the selected pie grows.
  static const double pieSelectedScale = 1.04;

  /// The detail row under the chart: corner radius, vertical padding, the
  /// icon circle and its glyph.
  static const double detailRadius = 18;
  static const double detailPadV = 10;
  static const double detailIcon = 34;
  static const double detailGlyph = 16;

  /// The change-vs-last-month chip: vertical padding and its arrow.
  static const double changePadV = 5;
  static const double changeArrow = 12;
}

abstract final class AddTokens {
  /// A keypad key's height and the category chip's height.
  static const double keyHeight = 64;

  /// Keys while the subcategory chips are showing: the row they take must not
  /// push the last keys under Save.
  static const double compactKeyHeight = 56;
  static const double chipHeight = 40;

  /// The caret after the amount.
  static const double caretWidth = 2;
  static const double caretHeight = 56;

  /// Most digits of rupees the amount takes (below the 64-bit paise limit).
  static const int maxRupeeDigits = 9;

  /// Most lines the note field grows to before it scrolls.
  static const int noteLines = 3;
}

abstract final class ShellTokens {
  /// The gap around a snackbar: its side margins, and how far it floats above
  /// the bottom (the home indicator, or the floating nav bar on a tab).
  static const double snackGap = Space.s16;

  /// The snackbar itself is clear: the lit card inside it is the surface.
  static const Color snackClear = Color(0x00000000);

  /// The snackbar card's corner radius and inner padding.
  static const double snackRadius = Radii.small;
  static const EdgeInsets snackPadding = EdgeInsets.symmetric(
    horizontal: Space.s16,
    vertical: Space.s8,
  );

  /// How long a snack stays: plain, and with an action (time to reach Undo).
  static const Duration snackDuration = Duration(seconds: 4);
  static const Duration snackActionDuration = Duration(seconds: 6);
}

/// The Home Notification access nudge (#160).
abstract final class NudgeTokens {
  /// How long a dismissal hides the Home nudge.
  static const Duration snooze = Duration(days: 7);
}
