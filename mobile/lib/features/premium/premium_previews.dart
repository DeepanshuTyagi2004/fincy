import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/premium_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/dot_matrix.dart';

/// Blurred stand-in for the Trends chart behind the locked card.
class TrendsLockPreview extends StatelessWidget {
  const TrendsLockPreview({super.key});

  @override
  Widget build(BuildContext context) => const DotMatrix.bars(
    PremiumLockTokens.trendsBars,
    semanticsLabel: '',
    rows: PremiumTokens.barRows,
    step: PremiumTokens.barStep,
    radius: PremiumTokens.barRadius,
  );
}

/// Three skeleton payment rows: the blurred stand-in for the Recurring list.
class RecurringLockPreview extends StatelessWidget {
  const RecurringLockPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    Widget bar(double width) => SizedBox(
      width: width,
      height: PremiumLockTokens.previewLine,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.text3,
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(
              top: PremiumLockTokens.previewRowGap,
            ),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: PremiumLockTokens.previewDot,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.surface3,
                    ),
                  ),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(120),
                      const SizedBox(height: Space.s8),
                      bar(72),
                    ],
                  ),
                ),
                bar(48),
              ],
            ),
          ),
      ],
    );
  }
}
