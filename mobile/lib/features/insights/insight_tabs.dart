import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/glass_panel.dart';

/// Pill tabs with a selected pill that slides to the chosen tab (the
/// prototype's `.tabs` and `.ti`). Tabs share the width equally; a long label
/// shrinks to fit.
class InsightTabs extends StatelessWidget {
  const InsightTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced ? Duration.zero : FincyDurations.indicator;
    final text = Theme.of(context).textTheme.labelLarge!;

    return GlassPanel(
      kind: GlassKind.solid,
      radius: Radii.pill,
      child: SizedBox(
        height: Space.minTarget,
        child: LayoutBuilder(
          builder: (context, box) {
            // Space.s4 inset on each side of the track.
            final slot = (box.maxWidth - Space.s8) / labels.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  key: const ValueKey('insight-tab-pill'),
                  duration: duration,
                  curve: FincyCurves.overshoot,
                  top: Space.s4,
                  bottom: Space.s4,
                  left: Space.s4 + selected * slot,
                  width: slot,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.text,
                      borderRadius: BorderRadius.circular(Radii.pill),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const SizedBox(width: Space.s4),
                    for (var i = 0; i < labels.length; i++)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: i == selected,
                          excludeSemantics: true,
                          label: labels[i],
                          child: InkWell(
                            key: ValueKey('insight-tab-$i'),
                            customBorder: const StadiumBorder(),
                            onTap: () => onChanged(i),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: Space.s8,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: AnimatedDefaultTextStyle(
                                    duration: duration,
                                    style: text.copyWith(
                                      color: i == selected
                                          ? colors.bg
                                          : colors.text2,
                                    ),
                                    child: Text(labels[i], maxLines: 1),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(width: Space.s4),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
