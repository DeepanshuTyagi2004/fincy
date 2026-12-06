import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/rings_tokens.dart';
import '../app/theme/tokens.dart';

/// A glass chip that sits on a ring: [leading] (an orb or glyph), a [label] and
/// an optional [value], teal when it starts with `+` (money received). No
/// backdrop blur: satellites spin over live rings, so the fill is opaque and
/// stays legible (prototype `.rg .sat`).
class Satellite extends StatelessWidget {
  const Satellite({super.key, this.leading, required this.label, this.value});

  final Widget? leading;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final style = Theme.of(context).textTheme.labelSmall!;
    final shown = value;
    final received = shown != null && shown.startsWith('+');
    return Semantics(
      label: shown == null || shown.isEmpty ? label : '$label $shown',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface2,
          borderRadius: BorderRadius.circular(Radii.pill),
          border: Border.all(color: colors.glassLine),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            SatelliteTokens.padStart,
            SatelliteTokens.padY,
            SatelliteTokens.padEnd,
            SatelliteTokens.padY,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: SatelliteTokens.leadingGap),
              ],
              Flexible(
                child: Text(label, style: style.copyWith(color: colors.text)),
              ),
              if (shown != null && shown.isNotEmpty) ...[
                const SizedBox(width: SatelliteTokens.leadingGap),
                Text(
                  shown,
                  key: const ValueKey('satellite-value'),
                  style: style.copyWith(
                    color: received ? colors.accent : colors.text2,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
