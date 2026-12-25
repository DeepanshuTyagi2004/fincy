import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/fincy_button.dart';
import 'tip_copy.dart';
import '../../app/theme/control_tokens.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/poster_text.dart';
import '../../widgets/states.dart';

/// The largest open tip, on dark silk in the colour of its category.
class BiggestTipCard extends StatelessWidget {
  const BiggestTipCard({
    super.key,
    required this.tip,
    required this.onSeePayments,
    required this.onDismiss,
    required this.onSetBudget,
  });

  final SavingsTip tip;
  final VoidCallback onSeePayments;
  final VoidCallback onDismiss;

  /// Null for a tip about no one category.
  final VoidCallback? onSetBudget;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final copy = tipCopy(l10n, tip);
    final pick = tipPick(tip);
    return CoverCard(
      pigment: pick == null ? Pigments.plain : Pigments.of(pick),
      // The colours inside come from the card's light ink.
      child: Builder(
        builder: (context) {
          final colors = context.fincyColors;
          final dismiss = FincyButton(
            label: l10n.saveNotForMe,
            kind: FincyButtonKind.secondary,
            onPressed: onDismiss,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.saveBiggest,
                style: FincyType.body.copyWith(color: colors.soft),
              ),
              const SizedBox(height: Space.s12),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatRupees(tip.monthlySaving, paise: false),
                  style: FincyType.say48.copyWith(color: colors.text),
                ),
              ),
              const SizedBox(height: Space.s12),
              PosterText(
                copy.title,
                style: FincyType.say26.copyWith(color: colors.text),
              ),
              const SizedBox(height: Space.s8),
              Text(copy.why, style: FincyType.p.copyWith(color: colors.soft)),
              const SizedBox(height: Space.s24),
              FincyButton(
                label: l10n.saveSeePayments,
                onPressed: onSeePayments,
              ),
              const SizedBox(height: Space.s8),
              if (onSetBudget == null)
                dismiss
              else
                ButtonPair(
                  secondary: dismiss,
                  primary: FincyButton(
                    label: l10n.saveSetBudget,
                    kind: FincyButtonKind.secondary,
                    onPressed: onSetBudget,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One of the other open tips: the headline and saving, the reason in the
/// user's own figures, and its two actions.
class SaveTipCard extends StatelessWidget {
  const SaveTipCard({
    super.key,
    required this.tip,
    required this.onSeePayments,
    required this.onDismiss,
  });

  final SavingsTip tip;
  final VoidCallback onSeePayments;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final copy = tipCopy(l10n, tip);
    final title = Text(
      copy.title,
      maxLines: InsightsTokens.titleLines,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleMedium,
    );
    final saving = Text(
      formatRupees(tip.monthlySaving),
      maxLines: 1,
      style: FincyType.amount.copyWith(color: colors.text),
    );
    // Tile and amount sit level with the title, the actions under the words.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FincyAppTile.icon(copy.icon, category: tipPick(tip)),
          const SizedBox(width: ControlTokens.rowGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // At large text the amount goes under, so the title keeps
                // its width.
                if (stackButtons(context)) ...[
                  title,
                  FittedBox(fit: BoxFit.scaleDown, child: saving),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: title),
                      const SizedBox(width: Space.s12),
                      saving,
                    ],
                  ),
                Text(copy.why, style: FincyType.s.copyWith(color: colors.soft)),
                const SizedBox(height: Space.s8),
                Wrap(
                  spacing: Space.s8,
                  runSpacing: Space.s8,
                  children: [
                    for (final (label, onTap) in [
                      (l10n.saveSeePayments, onSeePayments),
                      (l10n.saveNotForMe, onDismiss),
                    ])
                      FincyButton(
                        label: label,
                        kind: FincyButtonKind.text,
                        expand: stackButtons(context),
                        onPressed: onTap,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
