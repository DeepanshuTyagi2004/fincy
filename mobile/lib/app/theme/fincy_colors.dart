import 'package:flutter/material.dart';

/// Every colour token from docs/design/fincy-theme/README.md and the
/// `:root` blocks of prototype.html, plus the finance meanings.
@immutable
class FincyColors extends ThemeExtension<FincyColors> {
  const FincyColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.line,
    required this.text,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.ink,
    required this.glass,
    required this.glassLine,
    required this.glassHi,
    required this.heroGlass,
    required this.navGlass,
    required this.dmOn,
    required this.dmOff,
    required this.rgLine,
    required this.catA,
    required this.catB,
    required this.error,
    required this.spend,
    required this.income,
    required this.needsReview,
    required this.transfer,
  });

  /// Dark theme (default look).
  static const FincyColors dark = FincyColors(
    bg: Color(0xFF0B0B0C),
    surface: Color(0xFF151517),
    surface2: Color(0xFF1E1E21),
    surface3: Color(0xFF2A2A2E),
    line: Color.fromRGBO(255, 255, 255, .07),
    text: Color(0xFFF4F4F5),
    text2: Color(0xFFA1A1AA),
    text3: Color(0xFF86868F),
    accent: Color(0xFF5CC8B2),
    onAccent: Color(0xFF04211C),
    accentSoft: Color.fromRGBO(92, 200, 178, .14),
    // The README lists ink for light only; dark reuses the same scope colour.
    ink: Color(0xFF121214),
    glass: Color.fromRGBO(255, 255, 255, .06),
    glassLine: Color.fromRGBO(255, 255, 255, .1),
    glassHi: Color.fromRGBO(255, 255, 255, .16),
    heroGlass: Color.fromRGBO(14, 14, 16, .42),
    navGlass: Color.fromRGBO(26, 26, 29, .62),
    dmOn: Color(0xFFA1A1AA),
    dmOff: Color.fromRGBO(255, 255, 255, .07),
    rgLine: Color.fromRGBO(255, 255, 255, .12),
    catA: Color(0xFFDADADE),
    catB: Color(0xFF7A7A82),
    error: Color(0xFFFF8A80),
    // Spent is plain text with a minus sign; received is teal with a plus.
    spend: Color(0xFFF4F4F5),
    income: Color(0xFF5CC8B2),
    needsReview: Color(0xFF5CC8B2),
    transfer: Color(0xFFA1A1AA),
  );

  /// Light theme.
  static const FincyColors light = FincyColors(
    bg: Color(0xFFEFEFEC),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFEDEDEA),
    surface3: Color(0xFFE0E0DC),
    line: Color.fromRGBO(0, 0, 0, .06),
    text: Color(0xFF111113),
    text2: Color(0xFF5C5C64),
    text3: Color(0xFF6A6A72),
    accent: Color(0xFF0A7363),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFDDF0EB),
    ink: Color(0xFF121214),
    glass: Color.fromRGBO(255, 255, 255, .82),
    glassLine: Color.fromRGBO(0, 0, 0, .06),
    glassHi: Color(0xFFFFFFFF),
    heroGlass: Color.fromRGBO(255, 255, 255, .66),
    navGlass: Color.fromRGBO(255, 255, 255, .66),
    dmOn: Color(0xFFA3A3AA),
    dmOff: Color.fromRGBO(0, 0, 0, .05),
    rgLine: Color.fromRGBO(0, 0, 0, .10),
    catA: Color(0xFF2E2E33),
    catB: Color(0xFFA3A3AA),
    error: Color(0xFFB3261E),
    spend: Color(0xFF111113),
    income: Color(0xFF0A7363),
    needsReview: Color(0xFF0A7363),
    transfer: Color(0xFF5C5C64),
  );

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color surface3;
  final Color line;
  final Color text;
  final Color text2;
  final Color text3;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color ink;
  final Color glass;
  final Color glassLine;
  final Color glassHi;
  final Color heroGlass;
  final Color navGlass;
  final Color dmOn;
  final Color dmOff;

  /// Dashed ring line (prototype `--rgline`).
  final Color rgLine;
  final Color catA;
  final Color catB;
  final Color error;
  final Color spend;
  final Color income;
  final Color needsReview;
  final Color transfer;

  @override
  FincyColors copyWith({
    Color? bg,
    Color? surface,
    Color? surface2,
    Color? surface3,
    Color? line,
    Color? text,
    Color? text2,
    Color? text3,
    Color? accent,
    Color? onAccent,
    Color? accentSoft,
    Color? ink,
    Color? glass,
    Color? glassLine,
    Color? glassHi,
    Color? heroGlass,
    Color? navGlass,
    Color? dmOn,
    Color? dmOff,
    Color? rgLine,
    Color? catA,
    Color? catB,
    Color? error,
    Color? spend,
    Color? income,
    Color? needsReview,
    Color? transfer,
  }) => FincyColors(
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    surface2: surface2 ?? this.surface2,
    surface3: surface3 ?? this.surface3,
    line: line ?? this.line,
    text: text ?? this.text,
    text2: text2 ?? this.text2,
    text3: text3 ?? this.text3,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    accentSoft: accentSoft ?? this.accentSoft,
    ink: ink ?? this.ink,
    glass: glass ?? this.glass,
    glassLine: glassLine ?? this.glassLine,
    glassHi: glassHi ?? this.glassHi,
    heroGlass: heroGlass ?? this.heroGlass,
    navGlass: navGlass ?? this.navGlass,
    dmOn: dmOn ?? this.dmOn,
    dmOff: dmOff ?? this.dmOff,
    rgLine: rgLine ?? this.rgLine,
    catA: catA ?? this.catA,
    catB: catB ?? this.catB,
    error: error ?? this.error,
    spend: spend ?? this.spend,
    income: income ?? this.income,
    needsReview: needsReview ?? this.needsReview,
    transfer: transfer ?? this.transfer,
  );

  @override
  FincyColors lerp(ThemeExtension<FincyColors>? other, double t) {
    if (other is! FincyColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return FincyColors(
      bg: mix(bg, other.bg),
      surface: mix(surface, other.surface),
      surface2: mix(surface2, other.surface2),
      surface3: mix(surface3, other.surface3),
      line: mix(line, other.line),
      text: mix(text, other.text),
      text2: mix(text2, other.text2),
      text3: mix(text3, other.text3),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentSoft: mix(accentSoft, other.accentSoft),
      ink: mix(ink, other.ink),
      glass: mix(glass, other.glass),
      glassLine: mix(glassLine, other.glassLine),
      glassHi: mix(glassHi, other.glassHi),
      heroGlass: mix(heroGlass, other.heroGlass),
      navGlass: mix(navGlass, other.navGlass),
      dmOn: mix(dmOn, other.dmOn),
      dmOff: mix(dmOff, other.dmOff),
      rgLine: mix(rgLine, other.rgLine),
      catA: mix(catA, other.catA),
      catB: mix(catB, other.catB),
      error: mix(error, other.error),
      spend: mix(spend, other.spend),
      income: mix(income, other.income),
      needsReview: mix(needsReview, other.needsReview),
      transfer: mix(transfer, other.transfer),
    );
  }
}

extension FincyColorsContext on BuildContext {
  FincyColors get fincyColors => Theme.of(this).extension<FincyColors>()!;
}
