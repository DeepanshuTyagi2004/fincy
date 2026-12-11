import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/tokens.dart';
import 'fincy_card.dart';

/// The segmented control: a lit pill track with a selected lit pill that
/// slides to the chosen segment (#80, the prototype's `.tabs` and `.ti`).
/// Segments share the width equally; a long label shrinks to fit. Each
/// segment is keyed `'$keyPrefix-<index>'` and the sliding pill
/// `'$keyPrefix-pill'`. [semanticLabels], when set, is what a screen reader
/// says for each segment in place of [labels] (for symbol labels such as `%`).
class FincySegmented extends StatelessWidget {
  const FincySegmented({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.keyPrefix = 'segment',
    this.semanticLabels,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  final String keyPrefix;
  final List<String>? semanticLabels;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced ? Duration.zero : FincyDurations.indicator;
    final text = Theme.of(context).textTheme.labelLarge!;

    return FincyCard(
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
                  key: ValueKey('$keyPrefix-pill'),
                  duration: duration,
                  curve: FincyCurves.overshoot,
                  top: Space.s4,
                  bottom: Space.s4,
                  left: Space.s4 + selected * slot,
                  width: slot,
                  child: const FincyCard(
                    radius: Radii.pill,
                    selected: true,
                    child: SizedBox.expand(),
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
                          label: (semanticLabels ?? labels)[i],
                          child: InkWell(
                            key: ValueKey('$keyPrefix-$i'),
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
                                          ? colors.text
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
