/// The progress glow (#115): the thin accent line along the top edge of the
/// app while messages are read.
abstract final class ReadGlowTokens {
  /// One sweep of the shimmer across the screen.
  static const Duration sweep = Duration(milliseconds: 1400);

  /// A read shorter than this shows no line (a single payment message being
  /// classified), so the line and its announcement do not flicker.
  static const Duration showDelay = Duration(milliseconds: 400);

  /// Fade in and out.
  static const Duration fade = Duration(milliseconds: 200);
}
