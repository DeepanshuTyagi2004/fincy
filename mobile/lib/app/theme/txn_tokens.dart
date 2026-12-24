/// Transaction rows (#101, Mono look: `docs/design/mono` `c-row`, `c-tile`).
abstract final class TxnTokens {
  /// How far from the stored time the original-SMS fallback looks (#128).
  static const Duration smsLookupWindow = Duration(minutes: 2);

  /// The app tile of a row and the gap to the text (as `ControlTokens`).
  static const double tile = 44;
  static const double tileGap = 14;

  /// A brand colour below the first luminance blends into the dark page; one
  /// above the second blends into the light page. Both get the hairline ring.
  static const double darkBrandLuminance = .05;
  static const double lightBrandLuminance = .85;

  /// Lines of the name or note on the card of an entry being added, and of a
  /// category's name on its preview.
  static const int cardWordLines = 2;

  /// The outlined file on the statement import screen.
  static const double fileWidth = 168;
  static const double fileHeight = 216;

  /// The rule across a slip, in its own ink at this strength.
  static const double onSilkLine = .35;

  /// The silk on top of a payment's page: its height under the status bar, or
  /// this share of a short screen, and how far the sheet rises over it.
  static const double silkHeight = 392;
  static const double silkShare = .46;
  static const double sheetOverlap = 32;

  /// An amount with more characters than this ("₹9,999") is set smaller.
  static const int silkDigits = 6;
}
