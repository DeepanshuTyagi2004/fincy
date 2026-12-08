import 'package:flutter/material.dart';

/// Geist type roles (README "Type": hero 44/500, title 30/600, section 18/600,
/// body 15, label 13, caption 12). Colour comes from the theme, not here.
abstract final class FincyType {
  static const String family = 'Geist';

  /// [base] at an explicit [size], for the few readouts that sit between roles.
  static TextStyle sized(TextStyle base, double size) =>
      base.copyWith(fontSize: size);

  /// Money: tabular figures so amounts line up (UI_RULES.md §2).
  static const TextStyle amount = TextStyle(
    fontFamily: family,
    fontSize: 15.5,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// The hero figure on Home and Split.
  static const TextStyle heroAmount = TextStyle(
    fontFamily: family,
    fontSize: 44,
    fontWeight: FontWeight.w500,
    letterSpacing: -1.76,
    height: 1.1,
    leadingDistribution: TextLeadingDistribution.even,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static TextStyle _role(double size, FontWeight weight, {double? height}) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: weight,
        height: height,
        leadingDistribution: TextLeadingDistribution.even,
      );

  static TextTheme textTheme() => TextTheme(
    displayLarge: heroAmount,
    displayMedium: _role(36, FontWeight.w500, height: 1.1),
    displaySmall: _role(30, FontWeight.w600, height: 1.15),
    headlineLarge: _role(30, FontWeight.w600, height: 1.15),
    headlineMedium: _role(24, FontWeight.w600, height: 1.2),
    headlineSmall: _role(20, FontWeight.w600, height: 1.25),
    titleLarge: _role(18, FontWeight.w600, height: 1.3),
    titleMedium: _role(15.5, FontWeight.w500, height: 1.35),
    titleSmall: _role(13, FontWeight.w500, height: 1.35),
    bodyLarge: _role(16, FontWeight.w400, height: 1.45),
    bodyMedium: _role(15, FontWeight.w400, height: 1.45),
    bodySmall: _role(13, FontWeight.w400, height: 1.4),
    labelLarge: _role(15, FontWeight.w500, height: 1.3),
    labelMedium: _role(13, FontWeight.w500, height: 1.3),
    labelSmall: _role(12, FontWeight.w400, height: 1.3),
  );
}
