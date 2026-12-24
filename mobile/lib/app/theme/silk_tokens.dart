/// The silk and the paper grain (docs/design/mono).
abstract final class SilkTokens {
  /// The most silk over a card's ground: on brass, and on the dark colour of a
  /// category or group.
  static const double flowStrength = .5;
  static const double groupStrength = .45;

  /// Shader time of the still frame, and where the motion starts from.
  static const double stillTime = 14;

  /// Silk moves at most every this often.
  static const Duration frame = Duration(milliseconds: 33);

  /// Share of silk colour at the strong corner of the fallback gradient.
  static const double fallbackShare = .3;
}

abstract final class GrainTokens {
  /// Side of the repeated noise tile, in dp.
  static const int tile = 220;

  /// Steps of dot strength, and the strongest dot's alpha.
  static const int levels = 6;
  static const double maxAlpha = .09;

  /// The grain's brown, without alpha.
  static const int colour = 0x736147;

  /// Same tile every time.
  static const int seed = 7;
}
