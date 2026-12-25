import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';

/// A tint chip: a wash of its colour, filled solid when [selected]. The colour
/// is the [category]'s (a key or a pick), else the ink. Set [single] when only
/// one chip of the group can be chosen. Lay chips out in a `Wrap` with
/// `Space.s8` between.
class FincyChip extends StatelessWidget {
  const FincyChip({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.category,
    this.icon,
    this.single = false,
    this.semanticsLabel,
    this.expanded,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final String? category;
  final IconData? icon;
  final bool single;
  final String? semanticsLabel;

  /// Whether what it opens is open, shown by an arrow; null when it opens
  /// nothing.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final tones = category == null ? null : colors.category(category!);
    final dye = tones?.dye ?? colors.text;
    final fill = selected
        ? dye
        : Color.lerp(colors.page, dye, ControlTokens.chipTint)!;
    final ink = selected ? tones?.onDye ?? colors.page : colors.text;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: single,
      expanded: expanded,
      enabled: onTap != null,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: ControlTap(
        onTap: onTap,
        dim: onTap == null,
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(Radii.control),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: ControlTokens.chipHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ControlTokens.chipPadding,
                  vertical: Space.s8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: ControlTokens.smallIcon, color: ink),
                      const SizedBox(width: Space.s8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        style: Theme.of(
                          context,
                        ).textTheme.labelLarge!.copyWith(color: ink),
                      ),
                    ),
                    if (expanded != null) ...[
                      const SizedBox(width: Space.s4),
                      Icon(
                        expanded! ? Icons.expand_less : Icons.expand_more,
                        size: ControlTokens.smallIcon,
                        color: ink,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
