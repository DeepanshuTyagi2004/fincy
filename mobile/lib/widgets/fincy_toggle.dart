import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import 'control_tap.dart';

/// A switch drawn as two words, "Off On", the current one underlined. A screen
/// reader hears a switch named [label]. A null [onChanged] disables it.
class FincyToggle extends StatelessWidget {
  const FincyToggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final style = Theme.of(context).textTheme.labelLarge!;
    final tap = onChanged == null ? null : () => onChanged!(!value);

    Widget word(String text, bool chosen) => DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: chosen ? colors.text : colors.page.withValues(alpha: 0),
            width: ControlTokens.stroke,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: Space.s4),
        child: Text(
          text,
          style: style.copyWith(
            color: chosen ? colors.text : colors.soft,
            fontWeight: chosen ? FontWeight.w500 : FontWeight.w400,
          ),
        ),
      ),
    );

    return Semantics(
      container: true,
      toggled: value,
      enabled: onChanged != null,
      label: label,
      excludeSemantics: true,
      onTap: tap,
      child: ControlTap(
        onTap: tap,
        dim: onChanged == null,
        radius: Radii.small,
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              word(l10n.controlOff, !value),
              const SizedBox(width: ControlTokens.toggleGap),
              word(l10n.controlOn, value),
            ],
          ),
        ),
      ),
    );
  }
}
