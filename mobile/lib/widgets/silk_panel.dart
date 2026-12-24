import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';
import 'silk.dart';

/// The black and brass card with silk flowing behind [child]; it takes no
/// colour of its own (#238, #246). Text and controls inside turn with it, so
/// read colours from a context below this widget.
class SilkPanel extends StatelessWidget {
  const SilkPanel({
    super.key,
    this.padding = const EdgeInsets.all(Space.screen),
    this.radius = Radii.card,
    required this.child,
  });

  final EdgeInsetsGeometry padding;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: ColoredBox(
        color: colors.ask,
        child: Silk(
          pigment: Pigments.brass,
          flowing: true,
          child: OnAskCard(
            child: Padding(
              padding: padding,
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
