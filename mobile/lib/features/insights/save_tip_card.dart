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

/// A tip's buttons: side by side, or stacked at large text.
class _TipActions extends StatelessWidget {
  const _TipActions({
    required this.kind,
    required this.onSeePayments,
    required this.onDismiss,
    this.onSetBudget,
  });

  final FincyButtonKind kind;
  final VoidCallback onSeePayments;
  final VoidCallback onDismiss;
  final VoidCallback? onSetBudget;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final stacked = stackButtons(context);
    Widget button(String label, FincyButtonKind kind, VoidCallback onTap) =>
        FincyButton(
          label: label,
          kind: kind,
          expand: stacked,
          onPressed: onTap,
        );
    final buttons = [
      button(l10n.saveSeePayments, kind, onSeePayments),
      if (onSetBudget != null) button(l10n.saveSetBudget, kind, onSetBudget!),
      button(l10n.saveNotForMe, FincyButtonKind.text, onDismiss),
    ];
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: buttons,
      );
    }
    return Wrap(spacing: Space.s8, runSpacing: Space.s8, children: buttons);
  }
}

/// The largest open tip, on the colour of its category.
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
      // The colours inside come from the card's dark ink.
      child: Builder(
        builder: (context) {
          final colors = context.fincyColors;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.saveBiggest,
                style: FincyType.body.copyWith(color: colors.text),
              ),
              const SizedBox(height: Space.s48),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatRupees(tip.monthlySaving),
                  style: FincyType.say48.copyWith(color: colors.text),
                ),
              ),
              const SizedBox(height: Space.s12),
              PosterText(
                copy.title,
                style: FincyType.say26.copyWith(color: colors.text),
              ),
              const SizedBox(height: Space.s8),
              Text(copy.why, style: FincyType.p.copyWith(color: colors.text)),
              const SizedBox(height: Space.s16),
              _TipActions(
                kind: FincyButtonKind.secondary,
                onSeePayments: onSeePayments,
                onSetBudget: onSetBudget,
                onDismiss: onDismiss,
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
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        copy.title,
                        maxLines: InsightsTokens.titleLines,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Text(
                      formatRupees(tip.monthlySaving),
                      style: FincyType.amount.copyWith(color: colors.text),
                    ),
                  ],
                ),
                Text(copy.why, style: FincyType.s.copyWith(color: colors.soft)),
                const SizedBox(height: Space.s8),
                _TipActions(
                  kind: FincyButtonKind.text,
                  onSeePayments: onSeePayments,
                  onDismiss: onDismiss,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
