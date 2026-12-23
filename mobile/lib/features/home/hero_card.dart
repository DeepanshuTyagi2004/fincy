import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/rolling_number.dart';

/// The placeholder for an amount that could not be read.
const unavailableDash = '—';

/// The month's big number with rolling digits. While Home hides amounts a tap
/// shows it for a moment. A screen reader hears [label] with the amount.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.amount,
    required this.label,
    this.onRetry,
  });

  /// Null while the total loads or when it could not be read: a dash, never a
  /// made-up zero.
  final Paise? amount;

  /// What the number is: "Spent in December".
  final String label;

  /// Set only when the read failed.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) =>
      PeekMask(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    final shown = amount;
    final masked = AmountMask.of(context);
    final text = shown == null
        ? unavailableDash
        : masked
        ? maskedAmount
        : formatRupees(shown, paise: true);
    final paise = shown == null || masked
        ? ''
        : text.substring(text.lastIndexOf('.'));
    final whole = text.substring(0, text.length - paise.length);
    final spoken = shown == null || masked
        ? ''
        : formatRupees(shown, paise: true).replaceFirst('₹', '');
    return Semantics(
      container: true,
      // Keeps Retry a control of its own.
      explicitChildNodes: true,
      // Announces the swap between spent and received, and a picked day.
      liveRegion: true,
      label: label,
      value: shown != null
          ? (masked ? l10n.amountHiddenLabel : l10n.amountLabel(spoken))
          : onRetry == null
          ? l10n.heroLoading
          : l10n.heroUnavailable,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  textDirection: TextDirection.ltr,
                  children: [
                    RollingNumber(
                      whole,
                      style: FincyType.n74.copyWith(
                        color: shown == null ? colors.soft : colors.text,
                      ),
                    ),
                    if (paise.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Space.s12),
                        child: Text(
                          paise,
                          style: FincyType.n32.copyWith(color: colors.soft),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (shown == null && onRetry != null)
            FincyButton(
              key: const ValueKey('hero-retry'),
              label: l10n.homeErrorRetry,
              kind: FincyButtonKind.secondary,
              expand: false,
              onPressed: onRetry,
            ),
        ],
      ),
    );
  }
}
