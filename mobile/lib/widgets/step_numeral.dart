import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../l10n/gen/app_localizations.dart';

/// Where a setup flow stands, as a large numeral: "3 of 7".
class StepNumeral extends StatelessWidget {
  const StepNumeral({super.key, required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final style = FincyType.sized(FincyType.n44, ControlTokens.numeral);
    return Semantics(
      label: l10n.stepNumeralLabel(step, total),
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: ControlTokens.titleMaxScale,
        child: Text.rich(
          TextSpan(
            style: style.copyWith(color: colors.text),
            children: [
              TextSpan(text: '$step '),
              TextSpan(
                text: l10n.stepNumeralOf(total),
                style: TextStyle(
                  color: Color.lerp(
                    colors.page,
                    colors.text,
                    ControlTokens.dimInk,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
