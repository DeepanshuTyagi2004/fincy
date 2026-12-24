/// The silk and the paper grain (docs/design/mono).
abstract final class SilkTokens {
  /// A cover card: how far its silk leans to the deep colour and lifts toward
  /// white, and its hairlines.
  static const double coverShade = .25;
  static const double coverLift = .3;
  static const double coverLine = .27;

  /// The most silk over a card's ground: on brass, on a group's dark colour,
  /// and on a card that is all colour.
  static const double flowStrength = .32;
  static const double groupStrength = .45;
  static const double coverStrength = .8;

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
