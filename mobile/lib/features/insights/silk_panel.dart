import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/silk.dart';

/// One figure on colour: a card in the opposite colour to the page with
/// [pigment]'s silk behind [child], whose controls and text turn with it.
class InsightsSilkPanel extends StatelessWidget {
  const InsightsSilkPanel({
    super.key,
    required this.pigment,
    required this.child,
  });

  final Pigment pigment;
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
