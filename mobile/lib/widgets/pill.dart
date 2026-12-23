import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'fincy_card.dart';

/// A small rounded label with an optional icon (the prototype's `.pill`).
/// Wraps to a second line rather than overflow at large text sizes.
class FincyPill extends StatelessWidget {
  const FincyPill({
    super.key,
    required this.label,
    this.icon,
    this.iconColor,
    this.onTap,
  });

  final String label;
  final IconData? icon;

  /// The icon's colour; the text colour when null.
  final Color? iconColor;

  /// Makes the pill a button, such as "3 transactions to review".
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    // A flat pill one step above a card, so it shows on the page and on a card.
    final pill = FincyCard(
      style: LitStyle(
        top: colors.press,
        bottom: colors.press,
        ring: colors.page.withValues(alpha: 0),
        edge: colors.page.withValues(alpha: 0),
      ),
      radius: Radii.pill,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.pillHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s12,
            vertical: Space.s4,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: Sizes.pillIcon,
                    color: iconColor ?? colors.text,
                  ),
                ),
                const SizedBox(width: Space.s8),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return pill;
    // The pill stays 32 dp tall; the tap area around it is 48 dp.
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Center(widthFactor: 1, heightFactor: 1, child: pill),
        ),
      ),
    );
  }
}
