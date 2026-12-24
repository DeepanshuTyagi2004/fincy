import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';
import 'poster_text.dart';

/// Headline tabs at the top of a page ("Spent Received"): large light words,
/// the chosen one bright. They wrap rather than cut at large text. Each is
/// keyed `'$keyPrefix-<index>'`.
class FincyTabs extends StatelessWidget {
  const FincyTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.keyPrefix = 'tab',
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
    final dim = Color.lerp(colors.page, colors.text, ControlTokens.dimInk)!;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: ControlTokens.titleMaxScale,
      child: Wrap(
        spacing: ControlTokens.tabGap,
        children: [
          for (var i = 0; i < labels.length; i++)
            Semantics(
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
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s8),
                  child: PosterText(
                    labels[i],
                    style: FincyType.say34.copyWith(
                      color: i == selected ? colors.text : dim,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
