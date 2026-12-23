import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/premium_tokens.dart';
import '../../app/theme/tokens.dart';

/// Blurred stand-in for the Trends chart behind the locked card: a year of
/// soft columns, in the card's own hairline so the words stay clear.
class TrendsLockPreview extends StatelessWidget {
  const TrendsLockPreview({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Space.screen),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final level in PremiumLockTokens.trendsBars)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s4),
              child: _Stand(height: level * Space.s16),
            ),
          ),
      ],
    ),
  );
}

/// Three skeleton payment rows: the blurred stand-in for the Recurring list.
class RecurringLockPreview extends StatelessWidget {
  const RecurringLockPreview({super.key});

  @override
  Widget build(BuildContext context) {
    Widget line(double width) =>
        _Stand(width: width, height: PremiumLockTokens.previewLine);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.screen),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(
                top: PremiumLockTokens.previewRowGap,
              ),
              child: Row(
                children: [
                  const _Stand(
                    width: PremiumLockTokens.previewDot,
                    height: PremiumLockTokens.previewDot,
                    radius: Radii.tile,
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        line(Space.s48 * 2),
                        const SizedBox(height: Space.s8),
                        line(Space.s48 + Space.s24),
                      ],
                    ),
                  ),
                  line(Space.s48),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A shape where something real would be. The card is the opposite colour to
/// the page, so it is drawn in that card's line.
class _Stand extends StatelessWidget {
  const _Stand({this.width, required this.height, this.radius = Radii.pill});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.fincyColors.askLine,
        borderRadius: BorderRadius.circular(radius),
      ),
    ),
  );
}
