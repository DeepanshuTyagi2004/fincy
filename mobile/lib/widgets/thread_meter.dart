import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/number_tokens.dart';
import '../l10n/gen/app_localizations.dart';

/// The thread meter: a thin line filled to [value] (0 to 1, clamped) in
/// [color], a category's dye or else the ink.
///
/// `ThreadMeter(value: spent / limit, color: colors.category(pick).dye)`
class ThreadMeter extends StatelessWidget {
  const ThreadMeter({
    super.key,
    required this.value,
    this.color,
    this.label,
    this.height = MeterTokens.height,
  });

  final double value;
  final Color? color;
  final double height;

  /// What is measured; the screen reader hears it before the share.
  final String? label;

  static const int _percent = 100;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final share = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    final says = AppLocalizations.of(
      context,
    ).meterPercent((value.isFinite ? value * _percent : 0).round());
    final radius = BorderRadius.circular(height);
    return Semantics(
      label: label,
      value: says,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(color: colors.line, borderRadius: radius),
          child: FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: share,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color ?? colors.text,
                borderRadius: radius,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
