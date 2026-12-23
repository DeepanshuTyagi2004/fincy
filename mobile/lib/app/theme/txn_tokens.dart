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

  /// The rule across a slip, in its own ink at this strength.
  /// Lines of the name or note on the card of an entry being added, and of a
  /// category's name on its preview.
  static const int cardWordLines = 2;

  /// The outlined file on the statement import screen.
  static const double fileWidth = 168;
  static const double fileHeight = 216;

  static const double onSilkLine = .35;
}
