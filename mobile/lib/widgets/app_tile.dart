import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../app/payee_tile.dart';
import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/tokens.dart';

enum AppTileSize {
  small(ControlTokens.tileSmall),
  normal(ControlTokens.tile),
  large(ControlTokens.tileLarge);

  const AppTileSize(this.side);

  final double side;
}

/// The square at the start of a row, drawn like an app icon: a bundled logo, a
/// category icon on its tint, or a person's initial in a circle. It is a
/// picture; the row's words name it.
class FincyAppTile extends StatelessWidget {
  /// A bundled logo asset (SVG or PNG). [bleed] is a full app icon that fills
  /// the tile; otherwise the mark sits padded on [background] (white when
  /// null). [tint] colours a one-colour mark. A file that fails to load shows
  /// the initial of [name].
  const FincyAppTile.logo(
    String this.asset, {
    super.key,
    this.name,
    this.bleed = false,
    this.background,
    this.tint,
    this.size = AppTileSize.normal,
    this.ring = false,
  }) : icon = null,
       category = null,
       color = null,
       face = false;

  /// An icon on the tint of [category] in its colour; with no category, on the
  /// plain tile in [color] (the ink when null).
  const FincyAppTile.icon(
    IconData this.icon, {
    super.key,
    this.category,
    this.color,
    this.size = AppTileSize.normal,
    this.ring = false,
  }) : asset = null,
       name = null,
       bleed = false,
       background = null,
       tint = null,
       face = false;

  /// A person: their initial in a circle.
  const FincyAppTile.face(
    String this.name, {
    super.key,
    this.background,
    this.color,
    this.size = AppTileSize.normal,
    this.ring = false,
  }) : asset = null,
       icon = null,
       category = null,
       bleed = false,
       tint = null,
       face = true;

  /// A payee with no logo and no category: the initial on a square tile.
  const FincyAppTile.initial(
    String this.name, {
    super.key,
    this.background,
    this.color,
    this.size = AppTileSize.normal,
    this.ring = false,
  }) : asset = null,
       icon = null,
       category = null,
       bleed = false,
       tint = null,
       face = false;

  final String? asset;
  final String? name;
  final IconData? icon;
  final String? category;
  final bool bleed;
  final bool face;
  final Color? background;
  final Color? color;
  final Color? tint;
  final AppTileSize size;

  /// A hairline round the tile, for a fill that would sink into the page (a
  /// logo always has one).
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final tones = category == null ? null : colors.category(category!);
    final side = size.side;
    final radius = BorderRadius.circular(
      face
          ? Radii.pill
          : size == AppTileSize.large
          ? Radii.tile * ControlTokens.tileLargeRound
          : Radii.tile,
    );
    final ink = tones?.dye ?? color ?? colors.text;
    final letter = initialsOf(name)?.characters.first;
    Widget initial(Color on) => Center(
      child: MediaQuery.withNoTextScaling(
        child: Text(
          letter ?? '?',
          style: FincyType.sized(
            FincyType.body,
            side * ControlTokens.tileText / ControlTokens.tile,
          ).copyWith(color: on, fontWeight: FontWeight.w500),
        ),
      ),
    );

    var fill = background ?? tones?.tint ?? colors.press;
    Widget child;
    final path = asset;
    if (path != null) {
      fill = background ?? ControlTokens.logoBackground;
      final filter = tint == null
          ? null
          : ColorFilter.mode(tint!, BlendMode.srcIn);
      final fit = bleed ? BoxFit.cover : BoxFit.contain;
      Widget broken(BuildContext _, Object _, StackTrace? _) => ColoredBox(
        color: colors.press,
        child: initial(colors.text),
      );
      final image = path.endsWith('.svg')
          ? SvgPicture.asset(
              path,
              fit: fit,
              colorFilter: filter,
              errorBuilder: broken,
            )
          : Image.asset(path, fit: fit, errorBuilder: broken);
      child = bleed
          ? image
          : Center(
              child: SizedBox.square(
                dimension: side * ControlTokens.logoShare,
                child: image,
              ),
            );
    } else if (icon != null) {
      child = Icon(
        icon,
        size: size == AppTileSize.small
            ? ControlTokens.smallIcon
            : ControlTokens.icon,
        color: ink,
      );
    } else {
      child = initial(ink);
    }

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: side,
        child: DecoratedBox(
          // A hairline so a black or white logo does not sink into the page.
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: path == null && !ring
                ? null
                : Border.all(color: colors.line),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: ColoredBox(color: fill, child: child),
          ),
        ),
      ),
    );
  }
}
