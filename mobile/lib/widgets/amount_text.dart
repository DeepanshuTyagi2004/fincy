import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../app/format.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../l10n/gen/app_localizations.dart';

/// Text roles for money. Each maps to a theme role, never a raw size.
enum AmountSize { small, medium, large, hero }

/// Money in Geist with tabular figures. The sign is printed (U+2212 for
/// spend, plus for income) so meaning never rests on colour alone, and the
/// screen reader gets a spoken label such as "minus 486 rupees".
class AmountText extends StatelessWidget {
  const AmountText(
    this.amount, {
    super.key,
    this.sign = AmountSign.none,
    this.paise = false,
    this.size = AmountSize.medium,
    this.alignment = AlignmentDirectional.centerEnd,
  });

  final Paise amount;
  final AmountSign sign;

  /// Show the paise, dimmed, as the design does on the Home hero.
  final bool paise;
  final AmountSize size;

  /// Where the text sits when it is scaled down to fit a narrow slot.
  final AlignmentGeometry alignment;

  TextStyle _style(TextTheme t) => switch (size) {
    AmountSize.small => t.titleSmall!,
    AmountSize.medium => FincyType.amount,
    AmountSize.large => t.headlineMedium!,
    AmountSize.hero => t.displayLarge!,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    final text = formatRupees(amount, paise: paise, sign: sign);

    final spoken = text.replaceFirst('₹', '').replaceFirst(RegExp('^[−+]'), '');
    final label = text.startsWith('−')
        ? l10n.amountSpentLabel(spoken)
        : text.startsWith('+')
        ? l10n.amountReceivedLabel(spoken)
        : l10n.amountLabel(spoken);

    final fraction = paise ? text.substring(text.lastIndexOf('.')) : '';
    final whole = paise
        ? text.substring(0, text.length - fraction.length)
        : text;
    final color = switch (sign) {
      AmountSign.spend => colors.spend,
      AmountSign.income => colors.income,
      AmountSign.none => colors.text,
    };
    final style = _style(Theme.of(context).textTheme).copyWith(
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: Text.rich(
            TextSpan(
              style: style,
              children: [
                TextSpan(text: whole),
                if (paise)
                  TextSpan(
                    text: fraction,
                    style: TextStyle(color: colors.text3),
                  ),
              ],
            ),
            maxLines: 1,
            softWrap: false,
          ),
        ),
      ),
    );
  }
}
