import 'dart:ui';

import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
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
  });

  final String title;
  final String benefit;
  final VoidCallback onUnlock;
  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final theme = Theme.of(context).textTheme;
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
            child: ColoredBox(
              color: colors.glass.withValues(alpha: LockTokens.veilAlpha),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: LockTokens.minHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.s16),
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
                      style: theme.bodySmall!.copyWith(color: colors.text2),
                    ),
                    const SizedBox(height: Space.s12),
                    FincyButton(
                      label: AppLocalizations.of(context).lockedUnlock,
                      onPressed: onUnlock,
                      expand: false,
                    ),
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
