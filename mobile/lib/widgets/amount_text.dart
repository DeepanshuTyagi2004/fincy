import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../app/format.dart';
import '../app/mask_amounts.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../l10n/gen/app_localizations.dart';

/// Text roles for money. Each maps to a theme role, never a raw size.
enum AmountSize { small, medium, large, hero, lead }

/// Money in Geist with tabular figures: medium 500 in a row, Light 300 and
/// tight when large, in whole rupees. The sign is printed (U+2212 for
/// spend, plus for income) so meaning never rests on colour alone, and the
/// screen reader gets a spoken label such as "minus 486 rupees".
class AmountText extends StatelessWidget {
  const AmountText(
    this.amount, {
    super.key,
    this.sign = AmountSign.none,
    this.size = AmountSize.medium,
    this.alignment = AlignmentDirectional.centerEnd,
    this.peekable = false,
    this.color,
    this.prefix = '',
  });

  final Paise amount;
  final AmountSign sign;

  final AmountSize size;

  /// Where the text sits when it is scaled down to fit a narrow slot.
  final AlignmentGeometry alignment;

  /// While Home hides amounts ([AmountMask]), a tap shows this one for
  /// [peekDuration]. Set on the Home hero only.
  final bool peekable;

  /// Overrides the colour the [sign] picks, for a type colour such as a card
  /// bill's amber.
  final Color? color;

  /// Printed before the amount, such as the transfer arrow.
  final String prefix;

  TextStyle _style(TextTheme t) => switch (size) {
    AmountSize.small => t.titleSmall!,
    AmountSize.medium => FincyType.amount,
    AmountSize.large => FincyType.n32,
    AmountSize.hero => t.displayLarge!,
    AmountSize.lead => FincyType.n52,
  };

  @override
  Widget build(BuildContext context) =>
      peekable ? PeekMask(child: Builder(builder: _build)) : _build(context);

  Widget _build(BuildContext context) {
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    final masked = AmountMask.of(context);
    final text = masked
        ? maskedAmount
        : '$prefix${formatRupees(amount, sign: sign)}';

    final spoken = text
        .replaceFirst('₹', '')
        .replaceFirst(RegExp('^[−+]|^${RegExp.escape(prefix)}'), '')
        .trim();
    final label = masked
        ? l10n.amountHiddenLabel
        : text.startsWith('−')
        ? l10n.amountSpentLabel(spoken)
        : text.startsWith('+')
        ? l10n.amountReceivedLabel(spoken)
        : l10n.amountLabel(spoken);

    final tone =
        color ??
        switch (sign) {
          AmountSign.spend => colors.spend,
          AmountSign.income => colors.income,
          AmountSign.none => colors.text,
        };
    final style = _style(
      Theme.of(context).textTheme,
    ).copyWith(color: tone, fontFeatures: const [FontFeature.tabularFigures()]);

    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: Text(text, style: style, maxLines: 1, softWrap: false),
        ),
      ),
    );
  }
}
