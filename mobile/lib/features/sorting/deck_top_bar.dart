import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/read_glow_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';

/// The only chrome of a Full view deck: a round close button, the progress
/// line (answered of the count when the page opened) and "{n} cards left". Keys are
/// `{keyPrefix}-close` and `{keyPrefix}-progress`.
class DeckTopBar extends StatelessWidget {
  const DeckTopBar({
    super.key,
    required this.keyPrefix,
    required this.closeLabel,
    required this.answered,
    required this.total,
  });

  final String keyPrefix;
  final String closeLabel;
  final int answered;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final share = total == 0 ? 1.0 : answered / total;
    void close() => context.canPop() ? context.pop() : context.go(Routes.home);
    return Padding(
      padding: const EdgeInsets.only(
        top: Space.s8,
        left: Space.screen,
        right: Space.screen,
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: closeLabel,
            excludeSemantics: true,
            onTap: close,
            child: FincyCard(
              key: ValueKey('$keyPrefix-close'),
              radius: Radii.pill,
              onTap: close,
              child: const SizedBox.square(
                dimension: Space.minTarget,
                child: Icon(Icons.close_rounded),
              ),
            ),
          ),
          const SizedBox(width: Space.s16),
          Expanded(
            child: Semantics(
              label: l10n.justPaidProgressLabel(answered, total),
              child: ExcludeSemantics(
                child: Stack(
                  children: [
                    Container(
                      height: ReadGlowTokens.height,
                      color: colors.surface3,
                    ),
                    FractionallySizedBox(
                      key: ValueKey('$keyPrefix-progress'),
                      widthFactor: share,
                      child: Container(
                        height: ReadGlowTokens.height,
                        decoration: BoxDecoration(
                          color: colors.accent,
                          boxShadow: [
                            BoxShadow(
                              color: colors.accent.withValues(
                                alpha: ReadGlowTokens.glowAlpha,
                              ),
                              blurRadius: ReadGlowTokens.glowSigma,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: Space.s16),
          // Wraps at large text rather than push the bar off the screen.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth:
                  MediaQuery.sizeOf(context).width * Sizes.rowTrailingShare,
            ),
            child: Text(
              l10n.justPaidLeft(total - answered),
              textAlign: TextAlign.end,
              style: Theme.of(
                context,
              ).textTheme.labelMedium!.copyWith(color: colors.text2),
            ),
          ),
        ],
      ),
    );
  }
}
