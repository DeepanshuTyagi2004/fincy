import 'package:flutter/material.dart';

import 'pigments.dart';

/// Every colour token of the Mono look (docs/design/mono), plus the finance
/// meanings. Colour only means a spending category (`pigments.dart`).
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
    required this.faint,
    required this.ask,
    required this.askInk,
    required this.askSoft,
    required this.askLine,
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
    required this.txn,
    required this.litCard,
    required this.litSelected,
    required this.litButton,
  });

  /// The ink theme: black page, white ink (docs/design/mono, `INKS` 1).
  /// Formulas for the steps between page and ink: `studio/kit.css`.
  static const FincyColors dark = FincyColors(
    bg: Color(0xFF000000),
    surface: Color(0xFF121212),
    surface2: Color(0xFF1C1C1C),
    surface3: Color(0xFF262626),
    line: Color(0xFF262626),
    text: Color(0xFFFFFFFF),
    text2: Color(0xFFA8A8A8),
    text3: Color(0xFFA8A8A8),
    faint: Color(0xFF4D4D4D),
    ask: Color(0xFFF7F7F7),
    askInk: Color(0xFF000000),
    askSoft: Color(0xFF3D3D3D),
    askLine: Color(0xFFC2C2C2),
    accent: Color(0xFFFFFFFF),
    onAccent: Color(0xFF000000),
    accentSoft: Color(0xFF1C1C1C),
    ink: Color(0xFF121214),
    glassLine: Color(0xFF262626),
    dmOn: Color(0xFFA8A8A8),
    dmOff: Color(0xFF262626),
    rgLine: Color(0xFF262626),
    catA: Color(0xFFFFFFFF),
    catB: Color(0xFFA8A8A8),
    error: Color(0xFFFF6A5C),
    spend: Color(0xFFFFFFFF),
    income: Color(0xFFFFFFFF),
    needsReview: Color(0xFFFFFFFF),
    transfer: Color(0xFFA8A8A8),
    txn: TxnColors.dark,
    litCard: LitStyle(
      top: Color(0xFF121212),
      bottom: Color(0xFF121212),
      ring: Color(0x00000000),
      edge: Color(0x00000000),
    ),
    litSelected: LitStyle(
      top: Color(0xFF121212),
      bottom: Color(0xFF121212),
      ring: Color(0xFFFFFFFF),
      edge: Color(0x00000000),
    ),
    litButton: LitStyle(
      top: Color(0xFFFFFFFF),
      bottom: Color(0xFFFFFFFF),
      ring: Color(0x00000000),
      edge: Color(0x00000000),
    ),
  );

  /// The paper theme: cream page, brown-black ink (`PAPERS` 1).
  static const FincyColors light = FincyColors(
    bg: Color(0xFFF5EEDF),
    surface: Color(0xFFFAF6ED),
    surface2: Color(0xFFE6DFD1),
    surface3: Color(0xFFD7D0C2),
    line: Color(0xFFD7D0C2),
    text: Color(0xFF1D1812),
    text2: Color(0xFF5E5850),
    text3: Color(0xFF5E5850),
    faint: Color(0xFFB4AEA2),
    ask: Color(0xFF231E18),
    askInk: Color(0xFFF5EEDF),
    askSoft: Color(0xFFC1BBAE),
    askLine: Color(0xFF514B43),
    accent: Color(0xFF1D1812),
    onAccent: Color(0xFFF5EEDF),
    accentSoft: Color(0xFFE6DFD1),
    ink: Color(0xFF121214),
    glassLine: Color(0xFFD7D0C2),
    dmOn: Color(0xFF5E5850),
    dmOff: Color(0xFFD7D0C2),
    rgLine: Color(0xFFD7D0C2),
    catA: Color(0xFF1D1812),
    catB: Color(0xFF5E5850),
    error: Color(0xFFB3261E),
    spend: Color(0xFF1D1812),
    income: Color(0xFF1D1812),
    needsReview: Color(0xFF1D1812),
    transfer: Color(0xFF5E5850),
    txn: TxnColors.light,
    litCard: LitStyle(
      top: Color(0xFFFAF6ED),
      bottom: Color(0xFFFAF6ED),
      ring: Color(0x00000000),
      edge: Color(0x00000000),
    ),
    litSelected: LitStyle(
      top: Color(0xFFFAF6ED),
      bottom: Color(0xFFFAF6ED),
      ring: Color(0xFF1D1812),
      edge: Color(0x00000000),
    ),
    litButton: LitStyle(
      top: Color(0xFF1D1812),
      bottom: Color(0xFF1D1812),
      ring: Color(0x00000000),
      edge: Color(0x00000000),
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

  /// Ticks, handles and outlines (30% ink). Not for text.
  final Color faint;

  /// The card that asks: the opposite of the page, its text, soft text and
  /// lines.
  final Color ask;
  final Color askInk;
  final Color askSoft;
  final Color askLine;
  /// Legacy name from the teal look: now the ink itself ([text]).
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  /// Legacy near-black for scrims and shadows in both themes. It is NOT the
  /// theme's ink: text and filled controls use [text].
  final Color ink;
  final Color glassLine;
  final Color dmOn;
  final Color dmOff;

  /// Legacy.
  final Color rgLine;
  final Color catA;
  final Color catB;
  final Color error;
  final Color spend;
  final Color income;
  final Color needsReview;
  final Color transfer;

  /// Transaction type colours and tile fallbacks (#101).
  final TxnColors txn;

  /// Every box: a flat [raised] fill.
  final LitStyle litCard;

  /// The selected box: [litCard] with an ink ring.
  final LitStyle litSelected;

  /// The primary button: a flat ink fill.
  final LitStyle litButton;

  /// The Mono names of the tokens above.
  Color get page => bg;
  Color get soft => text2;
  Color get raised => surface;
  Color get press => surface2;
  Color get danger => error;

  Brightness get brightness =>
      ThemeData.estimateBrightnessForColor(bg);

  /// The pigment of a category key or pick, ready to paint on this theme.
  CategoryTones category(String pick) =>
      Pigments.of(pick).tones(brightness, bg);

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
    Color? faint,
    Color? ask,
    Color? askInk,
    Color? askSoft,
    Color? askLine,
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
    TxnColors? txn,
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
    faint: faint ?? this.faint,
    ask: ask ?? this.ask,
    askInk: askInk ?? this.askInk,
    askSoft: askSoft ?? this.askSoft,
    askLine: askLine ?? this.askLine,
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
    txn: txn ?? this.txn,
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
      faint: mix(faint, other.faint),
      ask: mix(ask, other.ask),
      askInk: mix(askInk, other.askInk),
      askSoft: mix(askSoft, other.askSoft),
      askLine: mix(askLine, other.askLine),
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
      txn: TxnColors.lerp(txn, other.txn, t),
      litCard: LitStyle.lerp(litCard, other.litCard, t),
      litSelected: LitStyle.lerp(litSelected, other.litSelected, t),
      litButton: LitStyle.lerp(litButton, other.litButton, t),
    );
  }
}

/// Colours of the transaction rows (#101). Each type colour is used for text
/// (type label, amount) and meets 4.5:1 against the page and card surfaces in
/// its theme. Spend and received also differ by label and sign, not hue alone.
@immutable
class TxnColors {
  const TxnColors({
    required this.spend,
    required this.received,
    required this.transfer,
    required this.cardBill,
    required this.check,
    required this.linked,
    required this.neutralTiles,
  });

  static const TxnColors dark = TxnColors(
    spend: Color(0xFFFFFFFF),
    received: Color(0xFFFFFFFF),
    transfer: Color(0xFFA8A8A8),
    cardBill: Color(0xFFA8A8A8),
    check: Color(0xFFFFFFFF),
    linked: Color(0xFFA8A8A8),
    neutralTiles: [
      Color(0xFF141414),
      Color(0xFF171717),
      Color(0xFF1A1A1A),
      Color(0xFF1C1C1C),
      Color(0xFF1F1F1F),
      Color(0xFF212121),
    ],
  );

  static const TxnColors light = TxnColors(
    spend: Color(0xFF1D1812),
    received: Color(0xFF1D1812),
    transfer: Color(0xFF5E5850),
    cardBill: Color(0xFF5E5850),
    check: Color(0xFF1D1812),
    linked: Color(0xFF5E5850),
    neutralTiles: [
      Color(0xFFE4DDCF),
      Color(0xFFE2DBCD),
      Color(0xFFDFD9CB),
      Color(0xFFDDD6C8),
      Color(0xFFDBD4C6),
      Color(0xFFD9D2C4),
    ],
  );

  /// Initial on a brand-coloured tile: white or near-black, whichever reads
  /// better on the brand colour.
  static const Color initialLight = Color(0xFFFFFFFF);
  static const Color initialDark = Color(0xFF1A1A1A);

  final Color spend;
  final Color received;
  final Color transfer;
  final Color cardBill;
  final Color check;

  /// A clubbed group of linked payments (#105).
  final Color linked;

  /// The fixed cycle of tile colours for a payee with no logo and no brand
  /// colour; which one a payee gets is a stable hash of its name.
  final List<Color> neutralTiles;

  /// White or near-black initial, by WCAG contrast against [tile].
  static Color initialOn(Color tile) {
    final lum = tile.computeLuminance();
    final withLight = (1.05) / (lum + .05);
    final withDark = (lum + .05) / (initialDark.computeLuminance() + .05);
    return withLight >= withDark ? initialLight : initialDark;
  }

  static TxnColors lerp(TxnColors a, TxnColors b, double t) {
    Color mix(Color x, Color y) => Color.lerp(x, y, t)!;
    return TxnColors(
      spend: mix(a.spend, b.spend),
      received: mix(a.received, b.received),
      transfer: mix(a.transfer, b.transfer),
      cardBill: mix(a.cardBill, b.cardBill),
      check: mix(a.check, b.check),
      linked: mix(a.linked, b.linked),
      neutralTiles: [
        for (var i = 0; i < a.neutralTiles.length; i++)
          mix(a.neutralTiles[i], b.neutralTiles[i]),
      ],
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

  /// The same box with its ring in [color]: the outline look (#184).
  LitStyle withRing(Color color) =>
      LitStyle(top: top, bottom: bottom, ring: color, edge: edge);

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
