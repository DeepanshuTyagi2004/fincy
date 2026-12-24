import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';

/// A count on a solid ink pill; above [ControlTokens.badgeMax] it reads "99+".
/// Its text does not scale past the pill.
class FincyBadge extends StatelessWidget {
  const FincyBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.text,
        shape: const StadiumBorder(),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: ControlTokens.badge,
          minHeight: ControlTokens.badge,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ControlTokens.badgePadding,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: MediaQuery.withNoTextScaling(
              child: Text(
                count > ControlTokens.badgeMax
                    ? '${ControlTokens.badgeMax}+'
                    : '$count',
                style: FincyType.sized(
                  FincyType.s,
                  ControlTokens.badgeText,
                ).copyWith(color: colors.page, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
