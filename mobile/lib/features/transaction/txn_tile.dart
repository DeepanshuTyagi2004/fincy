import 'dart:ui' show PathMetric;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/merchant_logo.dart';
import '../../app/merchant_logos.g.dart';
import '../../app/payee_tile.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/txn_tokens.dart';
import 'entry_display.dart';

/// The type's text colour (#101).
Color txnKindColor(TxnColors colors, TxnKind kind) => switch (kind) {
  TxnKind.spend => colors.spend,
  TxnKind.received => colors.received,
  TxnKind.selfTransfer => colors.transfer,
  TxnKind.cardBill => colors.cardBill,
  TxnKind.check => colors.check,
  TxnKind.linked => colors.linked,
};

/// The round tile at the left of a transaction row (#101). A spend shows the
/// merchant's bundled logo, else its initial on its brand colour, else its
/// initial on a neutral colour picked from a fixed cycle by a stable hash of
/// the payee. A brand colour too dark or too light for the page gets the
/// hairline ring, so the tile does not vanish into the background. Other types
/// have a tinted tile in their own colour: received shows the sender's
/// initials, a transfer, a card bill and a linked group an icon, and a row
/// to check a dashed ring with a question mark.
class TxnTile extends StatelessWidget {
  const TxnTile({
    super.key,
    required this.entry,
    this.bundledLogos,
    this.fullLogos,
  });

  final LedgerEntry entry;

  /// Merchants with a bundled logo; a test passes its own.
  final Set<String>? bundledLogos;

  /// Merchants with an original full-colour logo; a test passes its own.
  final Map<String, FullLogo>? fullLogos;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final kind = entry.txnKind;
    final tone = txnKindColor(colors.txn, kind);
    final name = entry.payeeLabel.name;
    final initials = initialsOf(name);
    final text = Theme.of(context).textTheme.titleLarge!;
    Widget glyph(Color color) => initials == null
        ? Icon(entry.icon, color: color, size: TxnTokens.tileIcon)
        : FittedBox(
            child: Text(initials, style: text.copyWith(color: color)),
          );

    return switch (kind) {
      TxnKind.spend => _spend(context, colors, name, glyph),
      TxnKind.received => _tinted(tone, glyph(tone)),
      TxnKind.selfTransfer => _tinted(
        tone,
        Icon(Icons.swap_horiz_rounded, color: tone, size: TxnTokens.tileIcon),
      ),
      TxnKind.cardBill => _tinted(
        tone,
        Icon(Icons.credit_card_outlined, color: tone, size: TxnTokens.tileIcon),
      ),
      TxnKind.linked => _tinted(
        tone,
        Icon(Icons.link_rounded, color: tone, size: TxnTokens.tileIcon),
      ),
      TxnKind.check => SizedBox.square(
        dimension: TxnTokens.tile,
        child: CustomPaint(
          painter: _DashedRing(
            tone.withValues(alpha: TxnTokens.checkRingAlpha),
          ),
          child: Center(
            child: Icon(
              Icons.help_outline_rounded,
              color: tone,
              size: TxnTokens.tileIcon,
            ),
          ),
        ),
      ),
    };
  }

  Widget _tinted(Color tone, Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: tone.withValues(alpha: TxnTokens.fillAlpha),
      border: Border.all(
        color: tone.withValues(alpha: TxnTokens.ringAlpha),
        width: TxnTokens.ringWidth,
      ),
    ),
    child: SizedBox.square(
      dimension: TxnTokens.tile,
      child: Center(child: child),
    ),
  );

  Widget _spend(
    BuildContext context,
    FincyColors colors,
    String? name,
    Widget Function(Color) glyph,
  ) {
    final full = (fullLogos ?? bundledFullLogos)[entry.merchantId];
    final brand = full?.bg ?? entry.merchantColor;
    final Color fill;
    final Color ink;
    final Border? ring;
    final List<BoxShadow>? glow;
    if (brand != null) {
      fill = Color(brand);
      ink = TxnColors.initialOn(fill);
      final lum = fill.computeLuminance();
      final blends =
          lum < TxnTokens.darkBrandLuminance ||
          (Theme.of(context).brightness == Brightness.light &&
              lum > TxnTokens.lightBrandLuminance);
      ring = blends
          ? Border.all(color: colors.line, width: TxnTokens.ringWidth)
          : null;
      glow = [
        BoxShadow(
          color: fill.withValues(alpha: TxnTokens.glowAlpha),
          blurRadius: TxnTokens.glowBlur,
        ),
      ];
    } else {
      final cycle = colors.txn.neutralTiles;
      fill = cycle[neutralTileIndex(name, cycle.length)];
      ink = colors.txn.spend;
      ring = Border.all(color: colors.line, width: TxnTokens.ringWidth);
      glow = null;
    }
    Widget tile(Widget child) => DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: ring,
        boxShadow: glow,
      ),
      child: SizedBox.square(
        dimension: TxnTokens.tile,
        child: Center(child: child),
      ),
    );
    final initial = tile(glyph(ink));
    final fullAsset = merchantFullLogoAsset(
      entry.merchantId,
      bundled: fullLogos ?? bundledFullLogos,
    );
    if (full != null && fullAsset != null) {
      return _fullLogo(tile, fullAsset, full, () => glyph(ink));
    }
    final logo = merchantLogoAsset(
      entry.merchantId,
      bundled: bundledLogos ?? bundledMerchantLogos,
    );
    if (logo == null) return initial;
    return tile(
      SvgPicture.asset(
        logo,
        width: TxnTokens.tileLogo,
        height: TxnTokens.tileLogo,
        colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => glyph(ink),
      ),
    );
  }

  /// The merchant's own logo, untinted (#114): inside the circle with room
  /// around it, or filling it for an opaque square app icon. A file that
  /// fails to load shows the initial.
  Widget _fullLogo(
    Widget Function(Widget) tile,
    String asset,
    FullLogo full,
    Widget Function() fallback,
  ) {
    final size = full.bleed ? TxnTokens.tile : TxnTokens.tileFullLogo;
    final Widget picture = full.ext == 'svg'
        ? SvgPicture.asset(
            asset,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => fallback(),
          )
        : Image.asset(
            asset,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => fallback(),
          );
    // A tight box: SvgPicture alone grows to the tile's width.
    final boxed = SizedBox.square(dimension: size, child: picture);
    return tile(full.bleed ? ClipOval(child: boxed) : boxed);
  }
}

/// A dashed circle, the ring of a row to check.
class _DashedRing extends CustomPainter {
  const _DashedRing(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = TxnTokens.ringWidth;
    final circle = Path()
      ..addOval((Offset.zero & size).deflate(TxnTokens.ringWidth));
    for (final PathMetric metric in circle.computeMetrics()) {
      var at = 0.0;
      while (at < metric.length) {
        canvas.drawPath(metric.extractPath(at, at + TxnTokens.dash), paint);
        at += TxnTokens.dash + TxnTokens.dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.color != color;
}
