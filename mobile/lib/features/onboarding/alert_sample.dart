import 'package:flutter/material.dart';

import '../../app/theme/control_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';

/// A drawing of a payment alert with its two actions. Nothing on it can be
/// pressed or read out: the words around it say what an alert does.
class AlertSample extends StatelessWidget {
  const AlertSample({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final soft = FincyType.s.copyWith(color: colors.soft);
    Widget pill(String label) => DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: colors.line, width: ControlTokens.stroke),
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s8,
        ),
        child: Text(label, style: FincyType.s.copyWith(color: colors.text)),
      ),
    );
    return ExcludeSemantics(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(Space.s16),
        decoration: BoxDecoration(
          color: colors.raised,
          borderRadius: BorderRadius.circular(Radii.tile),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.alertSampleFrom, style: soft),
            const SizedBox(height: Space.s4),
            Text(
              l10n.alertSampleTitle,
              style: FincyType.body.copyWith(color: colors.text),
            ),
            Text(l10n.alertSampleBody, style: soft),
            const SizedBox(height: Space.s12),
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                pill(l10n.alertSampleSplit),
                pill(l10n.alertSampleChange),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
