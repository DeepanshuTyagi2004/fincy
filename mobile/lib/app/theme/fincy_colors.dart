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
    required this.glassLine,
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
    required this.litCard,
    required this.litSelected,
    required this.litButton,
  });

  /// Dark theme (default look).
  static const FincyColors dark = FincyColors(
    // Near-black page under the lit cards (#80, canvas option 2 `#08080A`).
    bg: Color(0xFF08080A),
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
    glassLine: Color.fromRGBO(255, 255, 255, .1),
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
    litCard: LitStyle(
      top: Color(0xFF121215),
      bottom: Color(0xFF0C0C0E),
      ring: Color.fromRGBO(255, 255, 255, .06),
      edge: Color.fromRGBO(255, 255, 255, .09),
    ),
    litSelected: LitStyle(
      top: Color(0xFF121816),
      bottom: Color(0xFF0C0E0E),
      ring: Color.fromRGBO(92, 200, 178, .45),
      edge: Color.fromRGBO(140, 230, 210, .35),
      tint: Color.fromRGBO(92, 200, 178, .16),
      glow: BoxShadow(
        color: Color.fromRGBO(92, 200, 178, .35),
        offset: Offset(0, 10),
        blurRadius: 40,
        spreadRadius: -12,
      ),
    ),
    litButton: LitStyle(
      top: Color(0xFF74D9C4),
      bottom: Color(0xFF4FB9A3),
      ring: Color(0x00000000),
      edge: Color.fromRGBO(255, 255, 255, .35),
      glow: BoxShadow(
        color: Color.fromRGBO(92, 200, 178, .6),
        offset: Offset(0, 8),
        blurRadius: 24,
        spreadRadius: -8,
      ),
    ),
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
    glassLine: Color.fromRGBO(0, 0, 0, .06),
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
    litCard: LitStyle(
      top: Color(0xFFFFFFFF),
      bottom: Color(0xFFFAFAF9),
      ring: Color.fromRGBO(0, 0, 0, .06),
      edge: Color(0xFFFFFFFF),
    ),
    litSelected: LitStyle(
      top: Color(0xFFFFFFFF),
      bottom: Color(0xFFF6FAF9),
      ring: Color.fromRGBO(10, 115, 99, .4),
      edge: Color(0xFFFFFFFF),
      tint: Color.fromRGBO(10, 115, 99, .08),
      glow: BoxShadow(
        color: Color.fromRGBO(10, 115, 99, .2),
        offset: Offset(0, 10),
        blurRadius: 40,
        spreadRadius: -12,
      ),
    ),
    litButton: LitStyle(
      top: Color(0xFF0F8170),
      bottom: Color(0xFF0A6B5C),
      ring: Color(0x00000000),
      edge: Color.fromRGBO(255, 255, 255, .25),
      glow: BoxShadow(
        color: Color.fromRGBO(10, 115, 99, .35),
        offset: Offset(0, 8),
        blurRadius: 24,
        spreadRadius: -8,
      ),
    ),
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
  final Color glassLine;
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

  /// Every box (#80 "Lit edge"): near-black gradient, hairline ring, light on
  /// the top edge only.
  final LitStyle litCard;

  /// The selected or primary box: [litCard] plus a teal glow from behind.
  final LitStyle litSelected;

  /// The primary button: a lit teal gradient with a soft glow.
  final LitStyle litButton;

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
    Color? glassLine,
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
    LitStyle? litCard,
    LitStyle? litSelected,
    LitStyle? litButton,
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
    glassLine: glassLine ?? this.glassLine,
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
    litCard: litCard ?? this.litCard,
    litSelected: litSelected ?? this.litSelected,
    litButton: litButton ?? this.litButton,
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
      glassLine: mix(glassLine, other.glassLine),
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
      litCard: LitStyle.lerp(litCard, other.litCard, t),
      litSelected: LitStyle.lerp(litSelected, other.litSelected, t),
      litButton: LitStyle.lerp(litButton, other.litButton, t),
    );
  }
}

/// The colours of one "Lit edge" box (#80): a top-to-bottom gradient from
/// [top] to [bottom], a 1 px [ring], a 1 px [edge] of light along the top
/// inside the shape, and for the selected card and the primary button a
/// [tint] glowing down from the top centre and a [glow] behind the box.
@immutable
class LitStyle {
  const LitStyle({
    required this.top,
    required this.bottom,
    required this.ring,
    required this.edge,
    this.tint,
    this.glow,
  });

  final Color top;
  final Color bottom;
  final Color ring;
  final Color edge;
  final Color? tint;
  final BoxShadow? glow;

  static LitStyle lerp(LitStyle a, LitStyle b, double t) {
    Color mix(Color x, Color y) => Color.lerp(x, y, t)!;
    return LitStyle(
      top: mix(a.top, b.top),
      bottom: mix(a.bottom, b.bottom),
      ring: mix(a.ring, b.ring),
      edge: mix(a.edge, b.edge),
      tint: Color.lerp(a.tint, b.tint, t),
      glow: BoxShadow.lerp(a.glow, b.glow, t),
    );
  }
}

extension FincyColorsContext on BuildContext {
  FincyColors get fincyColors => Theme.of(this).extension<FincyColors>()!;
}
