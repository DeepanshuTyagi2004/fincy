import 'dart:ui';

/// The eight account hues the server stores as `orbHue`. Nothing draws them
/// any more; the profile still reads and saves the field.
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

abstract final class OrbTokens {
  /// The signed-in user's hue when the server sends none it knows.
  static const OrbHue meHue = OrbHue.violet;
}
