import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/count_up.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/pill.dart';

/// The frosted card over the hero art: what the month's total is, the amount
/// counting up to it, and a pill with the comparison. [label] and [pill]
/// cross-fade when the view swaps between spent and received.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.amount,
    required this.label,
    required this.pill,
  });

  final Paise amount;
  final String label;

  /// Null when there is nothing to compare.
  final String? pill;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced ? Duration.zero : FincyDurations.s;
    final spoken = formatRupees(amount, paise: true).replaceFirst('₹', '');

    return GlassPanel(
      radius: Radii.hero,
      fill: colors.heroGlass,
      padding: const EdgeInsets.symmetric(
        vertical: Space.s24,
        horizontal: Space.s16,
      ),
      child: SizedBox(
        width: double.infinity,
        child: Semantics(
          container: true,
          label: label,
          value: l10n.amountLabel(spoken),
          child: ExcludeSemantics(
            child: Column(
              children: [
                AnimatedSwitcher(
                  duration: duration,
                  child: Text(
                    label,
                    key: ValueKey(label),
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.labelMedium!.copyWith(color: colors.text2),
                  ),
                ),
                const SizedBox(height: Space.s8),
                CountUp(
                  value: amount,
                  builder: (context, shown) => AmountText(
                    shown,
                    size: AmountSize.hero,
                    paise: true,
                    alignment: Alignment.center,
                  ),
                ),
                const SizedBox(height: Space.s12),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: Sizes.pillHeight,
                  ),
                  child: AnimatedSwitcher(
                    duration: duration,
                    child: pill == null
                        ? const SizedBox.shrink(key: ValueKey('no-pill'))
                        : FincyPill(key: ValueKey(pill), label: pill!),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
