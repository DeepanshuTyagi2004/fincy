/// Sizes on the profile and settings screens.
abstract final class ProfileTokens {
  /// The Orbit rings on the profile and the orb inside them.
  static const double ringsSize = 300;
  static const double orbSize = 108;

  /// Where the first and second bank sit on the rings (degrees, 0 = top).
  static const double outerAngle = 40;
  static const double innerAngle = 215;

  /// The orb beside the name on Settings, and the swatches in the hue picker.
  static const double smallOrb = 56;

  /// Rings around the small orb on Settings (prototype `.st-hero`).
  static const double settingsRings = 132;
  static const double swatchOrb = 44;

  /// Orb inside the rings of the smaller pages.
  static const double pageOrb = 64;
  static const double pageRings = 200;

  /// Narrowest a stat tile gets before the row drops to fewer columns.
  static const double tileMinWidth = 110;
  static const int tileMaxColumns = 3;

  /// A day in the year grid.
  static const double yearDot = 8;

  /// Longest name and email the edit page accepts.
  static const int nameMaxLength = 60;
  static const int emailMaxLength = 120;
}

/// Lock screen (prototype `lock`).
abstract final class LockPageTokens {
  static const double ringsSize = 272;
  static const double orb = 128;
  static const double cardIcon = 64;

  /// Where the three chips sit on the outer ring (degrees, 0 = top).
  static const double lockedAngle = 322;
  static const double phoneAngle = 50;
  static const double hiddenAngle = 214;
}
