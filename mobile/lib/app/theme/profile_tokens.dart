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

  /// The mini screen on a theme card: its lines' widths as shares of one.
  static const themePreviewLines = [1.0, .8, .6];
  static const double themePreviewWidth = 112;
  static const double themePreviewLine = 3;
  static const double themeStroke = 1;
  static const double themeSelectedStroke = 2;

  /// Data and privacy: one card's share of the width, so the next one peeks.
  static const double privacyCardShare = 0.78;

  /// Longest name and email the edit page accepts.
  static const int nameMaxLength = 60;
  static const int emailMaxLength = 120;
}
