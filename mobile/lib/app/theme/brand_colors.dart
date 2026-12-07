import 'dart:ui';

/// Third-party brand marks keep their own colours in both themes (each
/// brand's guidelines forbid recolouring). Used only by brand marks.
abstract final class BrandColors {
  /// The four colours of Google's "G" mark.
  static const googleBlue = Color(0xFF4285F4);
  static const googleRed = Color(0xFFEA4335);
  static const googleYellow = Color(0xFFFBBC05);
  static const googleGreen = Color(0xFF34A853);
}
