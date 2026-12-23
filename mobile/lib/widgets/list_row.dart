import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'fincy_card.dart';

/// A list row (the prototype's `.tx`): round icon tile, title and subtitle that
/// truncate with an ellipsis, and a trailing widget (usually an `AmountText`)
/// that scales down rather than overflow. Grows with text size; at least 48 dp
/// tall.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.leading,
    this.trailing,
    this.onTap,
    this.semanticsLabel,
    this.titleMaxLines = 1,
    this.expanded,
    this.selected,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;

  /// The icon's colour; the text colour when null.
  final Color? iconColor;

  /// A widget in place of the round icon tile, such as an app's own icon.
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Spoken in place of the visible text, for example "Spent 250 rupees at
  /// Swiggy". Defaults to the title, subtitle and trailing text.
  final String? semanticsLabel;

  /// Lines the title may take before it truncates; null lets it wrap (an
  /// address or other text the user must read in full).
  final int? titleMaxLines;

  /// For a row that opens and closes something under it: whether it is open,
  /// as told to a screen reader. Null for any other row.
  final bool? expanded;

  /// Whether the row holds the current choice, as told to a screen reader.
  /// Null for a row that is not a choice.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;

    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Space.minTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s12),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: Space.s12),
              ] else if (icon != null) ...[
                FincyCard(
                  radius: Radii.pill,
                  child: SizedBox.square(
                    dimension: Sizes.tile,
                    child: Icon(
                      icon,
                      color: iconColor ?? colors.text,
                      size: Sizes.tileIcon,
                    ),
                  ),
                ),
                const SizedBox(width: Space.s12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: titleMaxLines,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall!.copyWith(color: colors.text3),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: Space.s12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                  ),
                  child: trailing,
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return Semantics(
      container: true,
      label: semanticsLabel,
      button: onTap != null,
      expanded: expanded,
      selected: selected,
      excludeSemantics: semanticsLabel != null,
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null ? row : InkWell(onTap: onTap, child: row),
      ),
    );
  }
}
