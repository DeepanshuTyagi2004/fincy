import 'dart:ui';

import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/premium_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/rings.dart';

/// What the blurred backdrop of a [PremiumLockedCard] shows.
enum LockedPreview { bars, rows }

/// Locked teaser for Trends and Recurring (prototype `lockedCard`): a blurred
/// sample of the real screen behind a veil, the lock, title, benefit, unlock
/// button and an optional Free-versus-Premium comparison. The shared
/// `LockedCard` paints its veil with `withValues(alpha:)`, which replaces the
/// glass alpha instead of scaling it and washes the dark card grey; this one
/// scales it as the prototype's `color-mix(glass 55%)` does.
class PremiumLockedCard extends StatelessWidget {
  const PremiumLockedCard({
    super.key,
    required this.title,
    required this.benefit,
    required this.onUnlock,
    this.preview = LockedPreview.bars,
    this.compare,
  });

  final String title;
  final String benefit;
  final VoidCallback onUnlock;
  final LockedPreview preview;

  /// Free and Premium values, or null for no comparison.
  final (String, String)? compare;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final theme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final compare = this.compare;
    final veil = colors.glass.withValues(
      alpha: colors.glass.a * LockTokens.veilAlpha,
    );
    return GlassPanel(
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: ExcludeFocus(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: LockTokens.previewOpacity,
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(
                        sigmaX: LockTokens.previewBlur,
                        sigmaY: LockTokens.previewBlur,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(Space.s16),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: preview == LockedPreview.bars
                              ? const DotMatrix.bars(
                                  PremiumLockTokens.trendsBars,
                                  semanticsLabel: '',
                                  rows: PremiumTokens.barRows,
                                  step: PremiumTokens.barStep,
                                  radius: PremiumTokens.barRadius,
                                )
                              : const _SampleRows(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(child: ColoredBox(color: veil)),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: LockTokens.minHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.s24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Rings(
                      size: LockTokens.ringSize,
                      ringCount: RingTokens.minCount,
                      center: ExcludeSemantics(
                        child: Icon(
                          Icons.lock_outline_rounded,
                          size: Sizes.tileIcon,
                          color: colors.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.s8),
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: theme.titleLarge,
                      ),
                    ),
                    const SizedBox(height: Space.s8),
                    Text(
                      benefit,
                      textAlign: TextAlign.center,
                      style: theme.bodyMedium!.copyWith(color: colors.text2),
                    ),
                    const SizedBox(height: Space.s16),
                    FincyButton(
                      label: l10n.lockedUnlock,
                      onPressed: onUnlock,
                      expand: false,
                    ),
                    if (compare != null) ...[
                      const SizedBox(height: Space.s16),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: _CompareChip(
                              label: l10n.premiumFreeShows,
                              value: compare.$1,
                            ),
                          ),
                          const SizedBox(width: Space.s8),
                          Flexible(
                            child: _CompareChip(
                              label: l10n.premiumPremiumShows,
                              value: compare.$2,
                              premium: true,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompareChip extends StatelessWidget {
  const _CompareChip({
    required this.label,
    required this.value,
    this.premium = false,
  });

  final String label;
  final String value;
  final bool premium;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final theme = Theme.of(context).textTheme;
    final tint = premium ? colors.accent : colors.text;
    return Semantics(
      label: '$label $value',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.glass,
          borderRadius: BorderRadius.circular(PremiumLockTokens.chipRadius),
          border: Border.all(color: premium ? colors.accent : colors.glassLine),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s12,
            vertical: Space.s8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                textAlign: TextAlign.center,
                style: theme.labelSmall!.copyWith(color: colors.text2),
              ),
              Text(
                value,
                textAlign: TextAlign.center,
                style: theme.titleMedium!.copyWith(color: tint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three skeleton payment rows: the blurred stand-in for the Recurring list.
class _SampleRows extends StatelessWidget {
  const _SampleRows();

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
            padding: const EdgeInsets.only(top: PremiumLockTokens.previewRowGap),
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
