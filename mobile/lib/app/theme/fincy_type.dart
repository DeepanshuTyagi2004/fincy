import 'package:flutter/material.dart';

/// Geist type roles of the Mono look. Colour comes from the theme, not here:
/// `p` and `s` are usually drawn in `soft`.
abstract final class FincyType {
  static const String family = 'Geist';

  /// [base] at an explicit [size], for the few readouts that sit between roles.
  static TextStyle sized(TextStyle base, double size) =>
      base.copyWith(fontSize: size);

  /// Money in a row: tabular figures so amounts line up (UI_RULES.md §2).
  static const TextStyle amount = TextStyle(
    fontFamily: family,
    fontSize: 15.5,
    fontWeight: FontWeight.w500,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Big money: Light 300, tight, tabular.
  static TextStyle _num(double size) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: FontWeight.w300,
    letterSpacing: -.05 * size,
    height: 1,
    leadingDistribution: TextLeadingDistribution.even,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// The free-plan wait's countdown.
  static final TextStyle n200 = _num(200);
  static final TextStyle n74 = _num(74);
  static final TextStyle n60 = _num(60);
  static final TextStyle n52 = _num(52);
  static final TextStyle n44 = _num(44);
  static final TextStyle n32 = _num(32);
  static final TextStyle n24 = _num(24);

  /// The hero figure on Home and Split.
  static final TextStyle heroAmount = n44;

  /// A sentence set large: questions and answers.
  static TextStyle _say(double size, double height, double tracking) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: FontWeight.w300,
        height: height,
        letterSpacing: tracking * size,
        leadingDistribution: TextLeadingDistribution.even,
      );

  static final TextStyle say48 = _say(48, 1, -.05);
  static final TextStyle say34 = _say(34, 1.08, -.045);

  /// On the card that asks: the amount, its question, and a sentence with no
  /// amount to lead it.
  static const TextStyle askAmount = TextStyle(
    fontFamily: family,
    fontSize: 64,
    fontWeight: FontWeight.w300,
    letterSpacing: -2.24,
    height: 1,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// On top of a payment's page: the payee, the amount, and an amount too long
  /// for that size.
  static final TextStyle silkPayee = _say(
    26,
    1.14,
    -.03,
  ).copyWith(fontWeight: FontWeight.w400);
  static final TextStyle silkAmount = askAmount.copyWith(
    fontSize: 88,
    letterSpacing: -4.84,
  );
  static final TextStyle silkAmountLong = askAmount.copyWith(
    fontSize: 66,
    letterSpacing: -3.63,
  );
  static final TextStyle askLine = _role(
    20,
    FontWeight.w500,
    height: 1.25,
  ).copyWith(letterSpacing: -.3);
  static final TextStyle askTitle = _role(
    25,
    FontWeight.w500,
    height: 1.18,
  ).copyWith(letterSpacing: -.55);

  static final TextStyle say26 = _say(26, 1.14, -.035);

  static final TextStyle heading = _role(
    20,
    FontWeight.w500,
    height: 1.3,
  ).copyWith(letterSpacing: -.4);
  static final TextStyle body = _role(16, FontWeight.w400, height: 1.4);
  static final TextStyle p = _role(15, FontWeight.w400, height: 1.4);
  static final TextStyle s = _role(13, FontWeight.w400, height: 1.4);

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
    displayMedium: _say(36, 1.1, -.045),
    displaySmall: _say(30, 1.15, -.045),
    headlineLarge: say34,
    headlineMedium: _say(26, 1.14, -.035),
    headlineSmall: heading,
    titleLarge: _role(18, FontWeight.w500, height: 1.3),
    titleMedium: _role(15.5, FontWeight.w500, height: 1.35),
    titleSmall: _role(13, FontWeight.w500, height: 1.35),
    bodyLarge: body,
    bodyMedium: p,
    bodySmall: s,
    labelLarge: _role(15, FontWeight.w500, height: 1.3),
    labelMedium: _role(13, FontWeight.w500, height: 1.3),
    labelSmall: _role(12, FontWeight.w400, height: 1.3),
  );
}
