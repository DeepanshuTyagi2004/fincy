import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/fincy_card.dart';

/// A pill that picks one option of a filter. Selected: filled. A 48 dp target.
class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: label,
      onTap: onSelected,
      child: InkWell(
        onTap: onSelected,
        borderRadius: BorderRadius.circular(Radii.pill),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Center(
            widthFactor: 1,
            child: FincyCard(
              radius: Radii.pill,
              selected: selected,
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s16,
                vertical: Space.s8,
              ),
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelLarge!.copyWith(
                  color: selected ? colors.text : colors.text2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
