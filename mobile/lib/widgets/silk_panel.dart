import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';
import 'silk.dart';

/// One figure on colour: a card in the opposite colour to the page with
/// [pigment]'s silk behind [child]. Text and controls inside turn with it, so
/// read colours from a context below this widget.
class SilkPanel extends StatelessWidget {
  const SilkPanel({
    super.key,
    required this.pigment,
    this.flow = SilkFlow.plain,
    required this.child,
  });

  final Pigment pigment;
  final SilkFlow flow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: ColoredBox(
        color: colors.ask,
        child: Silk(
          pigment: pigment,
          flow: flow,
          ground: colors.ask,
          child: OnAskCard(
            child: Padding(
              padding: const EdgeInsets.all(Space.screen),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
