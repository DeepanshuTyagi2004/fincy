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
  static const int nameMaxLines = 2;
  static const int segmentMaxLines = 1;
  static const double swatchOrb = 44;

  /// Orb inside the rings of the smaller pages.
  static const double pageOrb = 64;
  static const double pageRings = 200;

  /// The rings and orb on the edit page.
  static const double editRings = 170;
  static const double editOrb = 96;

  /// The bank glyph in the Banks hero, and the dot ring in Year, Milestones
  /// and Rules.
  static const double heroIcon = 28;
  static const double dotRingRadius = 54;
  static const int ringDots = 36;

  /// Narrowest a stat tile gets before the row drops to fewer columns.
  static const double tileMinWidth = 96;
  static const int tileMaxColumns = 3;

  /// A day in the year grid.
  static const double yearDot = 8;

  /// Longest name and email the edit page accepts.
  static const int nameMaxLength = 60;
  static const int emailMaxLength = 120;

  /// The year-in-dots strip and the milestone tiles on the Orbit profile.
  static const int stripRows = 4;
  static const double stripStep = 22;

  /// Dot columns per month in the strip (two, so seven months fill the card).
  static const int stripCols = 2;
  static const double stripRadius = 3.6;
  static const double milestoneBadge = 40;
  static const double milestoneMinWidth = 72;

  /// The Invite hero (bigger than other pages) and its reward satellite.
  static const double inviteRings = 240;
  static const double inviteAngle = 40;
}

/// The Touch-to-unlock card on the lock screen (prototype `.bio`).
abstract final class LockPageTokens {
  static const double cardIcon = 64;
}
