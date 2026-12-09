/// The progress glow (#115): the thin accent line along the top edge of the
/// app while messages are read.
abstract final class ReadGlowTokens {
  /// The line's thickness and the blur of the glow around it.
  static const double height = 2.5;
  static const double glowSigma = 4;

  /// Opacity of the faint track under the moving shimmer or the determinate
  /// part, and of the glow.
  static const double trackAlpha = .22;
  static const double glowAlpha = .7;

  /// Share of the width the moving shimmer covers.
  static const double shimmerShare = .35;

  /// One sweep of the shimmer across the screen.
  static const Duration sweep = Duration(milliseconds: 1400);

  /// A read shorter than this shows no line (a single payment message being
  /// classified), so the line and its announcement do not flicker.
  static const Duration showDelay = Duration(milliseconds: 400);

  /// Fade in and out.
  static const Duration fade = Duration(milliseconds: 200);
}
