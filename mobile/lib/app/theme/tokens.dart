/// Spacing on the 4-point scale (UI_RULES.md §2). No other numbers in layouts.
abstract final class Space {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s48 = 48;
}

/// Corner radii from the Fincy theme README ("Shape and spacing").
abstract final class Radii {
  static const double hero = 30;
  static const double card = 26;
  static const double tile = 14;
  static const double small = 12;

  /// Large enough to make any button or pill fully rounded.
  static const double pill = 999;
}
