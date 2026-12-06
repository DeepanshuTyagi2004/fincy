import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';

/// A section title (18/600) with an optional text action on the right
/// ("See all"). The action is a 48 dp target; a long title wraps.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'actionLabel and onAction go together',
       );

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: text.titleLarge),
          ),
        ),
        if (actionLabel != null) ...[
          const SizedBox(width: Space.s12),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: Space.minTarget,
                minWidth: Space.minTarget,
              ),
              child: InkWell(
                onTap: onAction,
                borderRadius: BorderRadius.circular(Radii.small),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    actionLabel!,
                    style: text.bodyMedium!.copyWith(color: colors.text2),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
