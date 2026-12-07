import 'dart:ui';

/// The eight orb hues (prototype HUES): highlight, body and deep tone.
enum OrbHue {
  azure(Color(0xFFBFE0FF), Color(0xFF4F8CFF), Color(0xFF2230C8)),
  violet(Color(0xFFE4CCFF), Color(0xFF9A6BFF), Color(0xFF5B2BC0)),
  rose(Color(0xFFFFC6D9), Color(0xFFFF5C8A), Color(0xFFB3205E)),
  amber(Color(0xFFFFE0A8), Color(0xFFFFA43D), Color(0xFFD2541B)),
  emerald(Color(0xFFC2F5D8), Color(0xFF34D399), Color(0xFF0B8A63)),
  cyan(Color(0xFFBDF1FF), Color(0xFF38BDF8), Color(0xFF0E7FB0)),
  fuchsia(Color(0xFFF5C6FF), Color(0xFFD946EF), Color(0xFF8E1FA3)),
  pearl(Color(0xFFFFFFFF), Color(0xFFD9D6D0), Color(0xFFA9A59E));

  const OrbHue(this.hi, this.mid, this.lo);
  final Color hi;
  final Color mid;
  final Color lo;
}

/// How an orb flows: shader speed, energy and petal count (prototype STATES).
class OrbFlow {
  const OrbFlow(this.speed, this.energy, this.petals);
  final double speed;
  final double energy;
  final double petals;
}

enum OrbState {
  calm(OrbFlow(.55, .9, 4), swells: false, reverts: false),
  pay(OrbFlow(1.9, 1.35, 4), swells: true, reverts: true),
  over(OrbFlow(1.3, 1.2, 6), swells: false, reverts: false),
  payday(OrbFlow(1.1, 1.4, 5), swells: true, reverts: false),
  premium(OrbFlow(1.1, 1.4, 5), swells: true, reverts: true);

  const OrbState(this.flow, {required this.swells, required this.reverts});
  final OrbFlow flow;

  /// Swells once on entry.
  final bool swells;

  /// Returns to calm once the swell ends (the prototype keeps only payday).
  final bool reverts;
}

/// Orb values (prototype `.orb .skin`, MOTION.md §8).
abstract final class OrbTokens {
  static const double half = .5;
  static const Color clear = Color(0x00000000);
  static const Color black = Color(0xFF000000);
  static const Color white = Color(0xFFFFFFFF);

  /// The signed-in user's orb and the signed-out orb use these hues.
  static const OrbHue meHue = OrbHue.violet;
  static const OrbHue guestHue = OrbHue.pearl;

  /// FNV-1a hash constants and the seed spread (idHash and orbSeed).
  static const int hashBasis = 2166136261;
  static const int hashPrime = 16777619;
  static const int hashMask = 0xFFFFFFFF;
  static const int seedShift = 3;
  static const int seedRange = 10000;
  static const double seedDivisor = 100;

  /// Time offset per seed (flow) and the fixed frame per seed (reduced motion).
  static const double seedTimeShift = .137;
  static const double stillScale = .37;
  static const double stillBase = 3;

  /// Swell: peak scale and length. Changing state eases in [easeRate] per
  /// second (about 400 ms to settle).
  static const double swellScale = 1.08;
  static const Duration swell = Duration(milliseconds: 900);
  static const double easeRate = 7;

  /// Longest frame step counted, so a stall does not jump the flow.
  static const double maxStep = .05;

  /// Skin, as fractions of the orb size.
  static const double shadowOffset = .14;
  static const double shadowBlur = .18;
  static const double shadowShrink = .12;
  static const double shadowAlpha = .6;
  static const double poolShift = .09;
  static const double poolStart = .7;
  static const double poolAlpha = .28;
  static const double lightShift = .035;
  static const double lightStart = .8;
  static const double lightAlpha = .5;
  static const double lineAlpha = .25;
  static const double lineWidth = .5;

  /// Highlight, top left: centre, radius and strengths.
  static const double highlightX = -.4;
  static const double highlightY = -.56;
  static const double highlightRadius = .6;
  static const double highlightAlpha = .85;
  static const double highlightMidAlpha = .3;
  static const double highlightMidStop = .4;

  /// Fallback sphere: light position and stops.
  static const double sphereX = -.3;
  static const double sphereY = -.4;
  static const double sphereRadius = 1.1;
  static const double sphereMidStop = .55;
}
