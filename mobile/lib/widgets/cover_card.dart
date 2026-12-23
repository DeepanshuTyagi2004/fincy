import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/pigments.dart';
import '../app/theme/silk_tokens.dart';
import '../app/theme/tokens.dart';
import 'silk.dart';

/// A card wholly covered in [pigment]'s bright silk, with dark ink on it in
/// both themes. Text, icons and buttons under it turn to that ink.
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
        cover: true,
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
