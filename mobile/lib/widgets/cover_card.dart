import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/pigments.dart';
import '../app/theme/silk_tokens.dart';
import '../app/theme/tokens.dart';
import 'silk.dart';
import 'silk_panel.dart';

/// A card wholly covered in [pigment]'s bright silk, with dark ink on it in
/// both themes; a plain one, of no category, is a black and brass [SilkPanel].
/// Text, icons and buttons under it turn to its ink (`Pigments.onBright`).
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
  Widget build(BuildContext context) {
    if (pigment == Pigments.plain) {
      return SilkPanel(padding: padding, child: child);
    }
    const ink = Pigments.onBright;
    final line = ink.withValues(alpha: SilkTokens.coverLine);
    final colors = FincyColors.light.copyWith(
      bg: pigment.bright,
      surface: pigment.bright,
      text: ink,
      text2: ink,
      text3: ink,
      line: line,
      faint: line,
    );
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: Silk(
        pigment: Pigment(
          Color.lerp(pigment.bright, pigment.deep, SilkTokens.coverShade)!,
          Color.lerp(pigment.bright, Pigments.onDeep, SilkTokens.coverLift)!,
        ),
        flowing: true,
        ground: pigment.bright,
        strength: SilkTokens.coverStrength,
        child: Theme(
          data: theme.copyWith(
            extensions: [colors],
            textTheme: theme.textTheme.apply(bodyColor: ink, displayColor: ink),
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: ink),
            child: IconTheme.merge(
              data: const IconThemeData(color: ink),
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
