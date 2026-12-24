import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/pigments.dart';
import '../app/theme/silk_tokens.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';
import 'silk.dart';

/// The dark card with silk flowing behind [child]: black and brass, or tinted
/// by a category's [pigment]. Text and controls inside turn with it, so
/// read colours from a context below this widget.
class SilkPanel extends StatelessWidget {
  const SilkPanel({
    super.key,
    this.pigment = Pigments.brass,
    this.padding = const EdgeInsets.all(Space.screen),
    this.radius = Radii.card,
    required this.child,
  });

  final Pigment pigment;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final coloured = pigment != Pigments.brass;
    final ground = coloured ? Pigments.groupGround(pigment) : colors.ask;
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: ColoredBox(
        color: ground,
        child: Silk(
          pigment: pigment,
          flowing: true,
          ground: ground,
          strength: coloured
              ? SilkTokens.groupStrength
              : SilkTokens.flowStrength,
          child: Theme(
            data: theme.copyWith(extensions: [colors.copyWith(ask: ground)]),
            child: OnAskCard(
              child: Padding(
                padding: padding,
                child: SizedBox(width: double.infinity, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
