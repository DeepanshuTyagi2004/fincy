import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/merchant_logo.dart';
import '../../app/merchant_logos.g.dart';
import '../../app/payee_tile.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/txn_tokens.dart';
import '../../widgets/app_tile.dart';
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

/// The app tile at the left of a transaction row (#101). A spend shows the
/// merchant's bundled logo, else its initial on its brand colour, else its
/// initial on a neutral colour picked from a fixed cycle by a stable hash of
/// the payee. Received money shows the sender's initial; a transfer, a card
/// bill, a linked group and a row to check show an icon. Colour here is only a
/// logo's own.
class TxnTile extends StatelessWidget {
  const TxnTile({
    super.key,
    required this.entry,
    this.bundledLogos,
    this.fullLogos,
    this.size = AppTileSize.normal,
    this.asPayee = false,
  });

  final LedgerEntry entry;

  /// The payee's own tile even for a linked payment: on its group's page the
  /// link mark would say nothing.
  final bool asPayee;

  /// Merchants with a bundled logo; a test passes its own.
  final Set<String>? bundledLogos;

  /// Merchants with an original full-colour logo; a test passes its own.
  final Map<String, FullLogo>? fullLogos;
  final AppTileSize size;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final name = entry.payeeLabel.name;

    Widget icon(IconData data) => FincyAppTile.icon(data, size: size);
    final kind = asPayee && entry.txnKind == TxnKind.linked
        ? entry.direction == Direction.debit
              ? TxnKind.spend
              : TxnKind.received
        : entry.txnKind;
    return switch (kind) {
      TxnKind.spend => _spend(context, colors, name),
      TxnKind.received =>
        initialsOf(name) == null
            ? icon(entry.icon)
            : FincyAppTile.initial(name!, size: size),
      TxnKind.selfTransfer => icon(Icons.swap_horiz_rounded),
      TxnKind.cardBill => icon(Icons.credit_card_outlined),
      TxnKind.linked => icon(Icons.link_rounded),
      TxnKind.check => icon(Icons.help_outline_rounded),
    };
  }

  Widget _spend(BuildContext context, FincyColors colors, String? name) {
    final full = (fullLogos ?? bundledFullLogos)[entry.merchantId];
    final fullAsset = merchantFullLogoAsset(
      entry.merchantId,
      bundled: fullLogos ?? bundledFullLogos,
    );
    if (full != null && fullAsset != null) {
      // The merchant's own logo, untinted (#114).
      return FincyAppTile.logo(
        fullAsset,
        name: name,
        bleed: full.bleed,
        background: full.bg == null ? null : Color(full.bg!),
        size: size,
      );
    }
    final brand = entry.merchantColor;
    final cycle = colors.txn.neutralTiles;
    final fill = brand == null
        ? cycle[neutralTileIndex(name, cycle.length)]
        : Color(brand);
    final ink = brand == null ? colors.text : TxnColors.initialOn(fill);
    final logo = merchantLogoAsset(
      entry.merchantId,
      bundled: bundledLogos ?? bundledMerchantLogos,
    );
    if (logo != null) {
      return FincyAppTile.logo(
        logo,
        name: name,
        background: fill,
        tint: ink,
        size: size,
      );
    }
    if (initialsOf(name) == null) {
      return FincyAppTile.icon(entry.icon, size: size);
    }
    // A colour near the page's own takes the hairline, so it does not sink.
    final lum = fill.computeLuminance();
    final blends =
        brand == null ||
        lum < TxnTokens.darkBrandLuminance ||
        (Theme.of(context).brightness == Brightness.light &&
            lum > TxnTokens.lightBrandLuminance);
    return FincyAppTile.initial(
      name!,
      background: fill,
      color: ink,
      ring: blends,
      size: size,
    );
  }
}
