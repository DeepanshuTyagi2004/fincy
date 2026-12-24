import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';

/// The segmented control inside a page: words on a rule, with an ink underline
/// that slides to the chosen one. Segments share the width equally; a long
/// label shrinks to fit. Each segment is keyed `'$keyPrefix-<index>'` and the
/// sliding underline `'$keyPrefix-pill'`. [semanticLabels], when set, is what a
/// screen reader says for each segment in place of [labels] (for symbol labels
/// such as `%`).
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
    // Taller at large text, so the words keep their size.
    final line = MediaQuery.textScalerOf(context).scale(text.fontSize!);
    final height = (line * text.height! + Space.s16).clamp(
      Space.minTarget,
      double.infinity,
    );

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = box.maxWidth / labels.length;
          return Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: ControlTokens.hairline,
                child: ColoredBox(color: colors.line),
              ),
              AnimatedPositionedDirectional(
                key: ValueKey('$keyPrefix-pill'),
                duration: duration,
                curve: FincyCurves.standard,
                bottom: 0,
                height: ControlTokens.underline,
                start: selected * slot,
                width: slot,
                child: ColoredBox(color: colors.text),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == selected,
                        inMutuallyExclusiveGroup: true,
                        excludeSemantics: true,
                        label: (semanticLabels ?? labels)[i],
                        onTap: () => onChanged(i),
                        child: ControlTap(
                          key: ValueKey('$keyPrefix-$i'),
                          radius: Radii.small,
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
                                        : colors.soft,
                                  ),
                                  child: Text(labels[i], maxLines: 1),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
