import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/fincy_card.dart';

/// A round outline icon button with its label under it: the channel tiles of
/// Invite to Fincy and the actions of a split. [color] is the ring and the
/// label; null is the plain text colour. [selected] lights the ring in the
/// accent.
class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.selected = false,
    this.radio = false,
  });

  /// The circle's size.
  static const double size = 60;

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final bool selected;

  /// Read as one of a group of choices rather than a button.
  final bool radio;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final tone = selected ? colors.accent : (color ?? colors.text);
    final text = Theme.of(context).textTheme.labelMedium!.copyWith(
      color: tone,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
    );
    return Semantics(
      button: !radio,
      inMutuallyExclusiveGroup: radio ? true : null,
      checked: radio ? selected : null,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.card),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: Space.minTarget),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FincyCard(
                radius: Radii.pill,
                style: selected
                    ? colors.litSelected
                    : (color == null
                          ? colors.litCard
                          : colors.litCard.withRing(color!)),
                child: SizedBox.square(
                  dimension: size,
                  child: Icon(icon, color: tone),
                ),
              ),
              const SizedBox(height: Space.s8),
              // Shrinks rather than wraps or overflows at large text.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: text, maxLines: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
