import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/save_more_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_arc.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import 'tip_copy.dart';

/// One open tip (mockup `save-more.html`): a dot ring round its icon, lit by
/// its share of the monthly total, the headline and rupee saving, the reason
/// in the user's own figures, and two actions.
class SaveTipCard extends StatelessWidget {
  const SaveTipCard({
    super.key,
    required this.tip,
    required this.share,
    required this.onSeePayments,
    required this.onDismiss,
  });

  final SavingsTip tip;

  /// This tip's saving as a fraction of the total, 0 to 1.
  final double share;
  final VoidCallback onSeePayments;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final copy = tipCopy(l10n, tip);
    final lit = (SaveMoreTokens.tipDots * share).round().clamp(
      1,
      SaveMoreTokens.tipDots,
    );
    Widget seePayments({required bool expand}) => FincyButton(
      label: l10n.saveSeePayments,
      kind: FincyButtonKind.secondary,
      expand: expand,
      onPressed: onSeePayments,
    );
    Widget notForMe({required bool expand}) => FincyButton(
      label: l10n.saveNotForMe,
      kind: FincyButtonKind.text,
      expand: expand,
      onPressed: onDismiss,
    );
    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  DotArc(
                    total: SaveMoreTokens.tipDots,
                    lit: lit,
                    teal: lit,
                    radius: SaveMoreTokens.tipRadius,
                  ),
                  ExcludeSemantics(
                    child: Icon(
                      copy.icon,
                      size: Sizes.tileIcon,
                      color: colors.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: Space.s12),
              Expanded(child: Text(copy.title, style: text.titleMedium)),
              const SizedBox(width: Space.s12),
              // Shrinks rather than overflow at large text on a small phone.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatRupees(tip.monthlySaving),
                    style: text.titleMedium!.copyWith(color: colors.accent),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s12),
          Text(copy.why, style: text.bodyMedium!.copyWith(color: colors.text2)),
          const SizedBox(height: Space.s12),
          // Large text stacks the buttons full width instead of overflowing.
          if (stackButtons(context)) ...[
            seePayments(expand: true),
            const SizedBox(height: Space.s8),
            notForMe(expand: true),
          ] else
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [seePayments(expand: false), notForMe(expand: false)],
            ),
        ],
      ),
    );
  }
}
