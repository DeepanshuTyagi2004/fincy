import 'package:flutter/material.dart';

import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';
import 'silk_panel.dart';

/// A dark card with [pigment]'s silk flowing behind [child], in both themes;
/// a plain one, of no category, is black and brass. Text, icons and buttons
/// under it turn to its light ink (`Pigments.onBrass`).
class CoverCard extends StatelessWidget {
  const CoverCard({
    super.key,
    required this.pigment,
    this.padding = const EdgeInsets.all(Space.screen),
    required this.child,
  });

  final Pigment pigment;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => SilkPanel(
    pigment: pigment == Pigments.plain ? Pigments.brass : pigment,
    padding: padding,
    child: child,
  );
}
