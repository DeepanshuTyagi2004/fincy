import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/count_up.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/pill.dart';

/// The placeholder for an amount that could not be read.
const unavailableDash = '—';

/// The frosted card over the hero art: what the month's total is, the amount
/// counting up to it, and a pill with the comparison. [label] and [pill]
/// cross-fade when the view swaps between spent and received.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.amount,
    required this.label,
    required this.pill,
    this.reading = false,
    this.onRetry,
    this.note,
    this.onNote,
    this.onPill,
  });

  /// Null while the total loads or when it could not be read: the hero shows a
  /// dash instead of a made-up zero.
  final Paise? amount;

  /// The ledger is still being read: the total is not final, so the card says
  /// so instead of showing a number or a dash.
  final bool reading;

  /// Retries reading the total. Set only when the read failed; while loading
  /// there is no retry.
  final VoidCallback? onRetry;

  final String label;

  /// Null when there is nothing to compare.
  final String? pill;

  /// A line under the pill, such as "2 unsure"; null for none. [onNote] makes
  /// it a button.
  final String? note;
  final VoidCallback? onNote;

  /// Makes the pill a button, when it names rows that can be listed.
  final VoidCallback? onPill;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced ? Duration.zero : FincyDurations.s;
    final shown = amount;
    final spoken = shown == null || AmountMask.of(context)
        ? ''
        : formatRupees(shown, paise: true).replaceFirst('₹', '');

    return FincyCard(
      selected: true,
      padding: const EdgeInsets.symmetric(
        vertical: Space.s24,
        horizontal: Space.s16,
      ),
      child: SizedBox(
        width: double.infinity,
        child: Semantics(
          container: true,
          // Announces the swap between spent and received.
          liveRegion: true,
          label: label,
          // Loading is neutral; only a failed read says it could not be read.
          value: reading
              ? l10n.stateReadingTitle
              : shown != null
              ? (spoken.isEmpty
                    ? l10n.amountHiddenLabel
                    : l10n.amountLabel(spoken))
              : onRetry == null
              ? l10n.heroLoading
              : l10n.heroUnavailable,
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
                if (reading)
                  Text(
                    l10n.stateReadingTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge!.copyWith(color: colors.text2),
                  )
                else if (shown == null)
                  Text(
                    unavailableDash,
                    style: Theme.of(
                      context,
                    ).textTheme.displayLarge!.copyWith(color: colors.text3),
                  )
                else
                  CountUp(
                    value: shown,
                    builder: (context, shown) => AmountText(
                      shown,
                      size: AmountSize.hero,
                      paise: true,
                      alignment: Alignment.center,
                      peekable: true,
                    ),
                  ),
                // No pill and no retry: no empty row (and no gap) under the
                // amount.
                if (shown != null && pill != null ||
                    shown == null && onRetry != null) ...[
                  const SizedBox(height: Space.s12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: Sizes.pillHeight,
                    ),
                    child: AnimatedSwitcher(
                      duration: duration,
                      child: shown == null
                          ? FincyButton(
                              key: const ValueKey('hero-retry'),
                              label: l10n.homeErrorRetry,
                              kind: FincyButtonKind.secondary,
                              onPressed: onRetry,
                            )
                          : FincyPill(
                              key: ValueKey(pill),
                              label: pill!,
                              onTap: onPill,
                            ),
                    ),
                  ),
                ],
                if (shown != null && note != null)
                  FincyButton(
                    key: const ValueKey('hero-note'),
                    label: note!,
                    kind: FincyButtonKind.text,
                    onPressed: onNote,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
