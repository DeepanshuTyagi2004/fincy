import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';
import 'fincy_badge.dart';

/// A bare icon in a 48 dp target. [label] is what a screen reader says and the
/// long-press tooltip; [badge] puts a count on the corner.
class FincyIconButton extends StatelessWidget {
  const FincyIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.badge = 0,
    this.badgeLabel,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final int badge;

  /// What the badge means, read after [label] ("3 new").
  final String? badgeLabel;

  /// The icon's colour; the ink when null.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      value: badge > 0 ? badgeLabel ?? '$badge' : null,
      excludeSemantics: true,
      onTap: onPressed,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: ControlTap(
          onTap: onPressed,
          dim: onPressed == null,
          radius: Radii.pill,
          child: SizedBox.square(
            dimension: Space.minTarget,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  icon,
                  size: ControlTokens.icon,
                  color: color ?? colors.text,
                ),
                if (badge > 0)
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: FincyBadge(badge),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
