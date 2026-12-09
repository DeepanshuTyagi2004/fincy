/// Transaction rows (#101, `docs/design/home/transactions-colour-coded.html`).
/// The Home week chart of #100 was replaced by the month calendar (#106).
abstract final class TxnTokens {
  /// How far from the stored time the original-SMS fallback looks (#128).
  static const Duration smsLookupWindow = Duration(minutes: 2);

  /// Round tile, its icon and initial, the gap to the text and the row's
  /// minimum height.
  static const double tile = 54;
  static const double tileIcon = 20;

  /// A merchant logo glyph, padded inside the round tile.
  static const double tileLogo = 28;

  /// An original full-colour logo (#114): the square that fits inside the
  /// round tile.
  static const double tileFullLogo = 38;
  static const double tileGap = 14;
  static const double rowMinHeight = 76;

  /// Tile ring width, and the dash and gap of the "check this" ring.
  static const double ringWidth = 1;
  static const double dash = 4;
  static const double dashGap = 3;

  /// Tint fill and ring strength of a typed tile; the check ring is stronger.
  static const double fillAlpha = .12;
  static const double ringAlpha = .5;
  static const double checkRingAlpha = .7;

  /// A brand colour below the first luminance blends into the dark page; one
  /// above the second blends into the light page. Both get the hairline ring.
  static const double darkBrandLuminance = .05;
  static const double lightBrandLuminance = .85;

  /// Glow behind a brand-coloured tile.
  static const double glowAlpha = .25;
  static const double glowBlur = 18;
}
