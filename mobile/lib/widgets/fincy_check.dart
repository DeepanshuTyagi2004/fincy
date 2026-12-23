import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';

/// A tick and nothing else: the tick when chosen, a short rule when not. A
/// screen reader hears a checkbox, or with [radio] one of a set of radios.
/// A null [onChanged] disables it; a chosen radio does not untick.
class FincyCheck extends StatelessWidget {
  const FincyCheck({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.radio = false,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;
  final bool radio;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final tap = onChanged == null ? null : () => onChanged!(radio || !value);
    return Semantics(
      container: true,
      checked: value,
      inMutuallyExclusiveGroup: radio,
      enabled: onChanged != null,
      label: label,
      excludeSemantics: true,
      onTap: tap,
      child: ControlTap(
        onTap: tap,
        dim: onChanged == null,
        radius: Radii.pill,
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: SizedBox.square(
            dimension: ControlTokens.check,
            child: value
                ? Icon(
                    Icons.check_rounded,
                    size: ControlTokens.icon,
                    color: colors.text,
                  )
                : Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(
                      width: ControlTokens.check,
                      height: ControlTokens.stroke,
                      child: ColoredBox(color: colors.faint),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
