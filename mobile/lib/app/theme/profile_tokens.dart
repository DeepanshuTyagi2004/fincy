/// Sizes on the profile and settings screens.
abstract final class ProfileTokens {
  /// Room above the big words of the cards that fill more of the screen.
  static const double farewellGap = 280;
  static const double aboutGap = 200;

  /// The rule sheet's category tiles to a row, and with large text.
  static const int ruleColumns = 5;
  static const int ruleColumnsLarge = 3;

  static const int oneLine = 1;

  /// Appearance: a theme's preview card and its outline.
  static const double themeCardHeight = 160;
  static const double themeStroke = 1;
  static const double themeSelectedStroke = 2;

  /// Data and privacy: one card's share of the width, so the next one peeks.
  static const double privacyCardShare = 0.78;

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

  /// Longest name and email the edit page accepts.
  static const int nameMaxLength = 60;
  static const int emailMaxLength = 120;

  /// The milestone tiles on the Orbit profile.
  static const double milestoneBadge = 40;
  static const double milestoneMinWidth = 72;

  /// The Invite hero (bigger than other pages) and its reward satellite.
  static const double inviteRings = 240;
  static const double inviteAngle = 40;
}

/// The line chart (`FincyLineChart`): spend month by month on the profile.
abstract final class LineChartTokens {
  /// Painted height of the chart.
  static const double height = 96;

  /// The line, a month's point, the newest point and the soft halo around it.
  static const double stroke = 2.5;
  static const double point = 3;
  static const double pointNow = 4.5;
  static const double halo = 9;

  /// The dashed limit line: stroke, dash and gap.
  static const double limitStroke = 1;
  static const double dash = 4;
  static const double gap = 4;

  /// The legend's line sample (width) before "Budget".
  static const double legendDash = 14;
}
