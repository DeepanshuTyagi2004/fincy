import 'dart:ui';

import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/premium_tokens.dart';
import '../app/theme/rings_tokens.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import 'dot_matrix.dart';
import 'fincy_button.dart';
import 'glass_panel.dart';
import 'rings.dart';

/// A Premium feature teaser (prototype `lockedCard`): a blurred [preview] of
/// the real thing behind a lock, the [title], the [benefit] and an unlock
/// button. The preview is decoration and hidden from screen readers. Without a
/// [preview] a sample dot chart stands in.
class LockedCard extends StatelessWidget {
  const LockedCard({
    super.key,
    required this.title,
    required this.benefit,
    required this.onUnlock,
    this.preview,
    this.compare,
  });

  final String title;
  final String benefit;
  final VoidCallback onUnlock;
  final Widget? preview;

  /// Free and Premium values for the comparison chips, or null for none.
  final (String, String)? compare;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final theme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final compare = this.compare;
    // Scale the glass alpha (prototype color-mix 55%); replacing it washes
    // dark cards grey and hides the benefit text.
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
                          child:
                              preview ??
                              const DotMatrix.bars(
                                LockTokens.previewBars,
                                semanticsLabel: '',
                                step: LockTokens.previewStep,
                                radius: LockTokens.previewDotRadius,
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: ColoredBox(color: veil),
          ),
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
                      // The lock on its own dark tile (prototype `.tc`), so
                      // it reads over the rings and the blurred preview.
                      center: ExcludeSemantics(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surface2,
                            shape: BoxShape.circle,
                            border: Border.all(color: colors.line),
                          ),
                          child: SizedBox.square(
                            dimension: Sizes.tile,
                            child: Icon(
                              Icons.lock_outline_rounded,
                              size: Sizes.tileIcon,
                              color: colors.text,
                            ),
                          ),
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
