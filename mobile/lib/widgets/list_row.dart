import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'app_tile.dart';

/// An open list row: a tile, title and subtitle that truncate with an
/// ellipsis, and a trailing widget (usually an `AmountText`) that scales down
/// rather than overflow. No box or rule; grows with text size.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.titleColor,
    this.leading,
    this.trailing,
    this.onTap,
    this.semanticsLabel,
    this.titleMaxLines = 1,
    this.subtitleMaxLines = 1,
    this.expanded,
    this.selected,
    this.chevron = false,
    this.footer,
    this.keepChildSemantics = false,
    this.customSemanticsActions,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;

  /// The icon's colour; the text colour when null.
  final Color? iconColor;

  /// The title's colour, such as for a destructive action.
  final Color? titleColor;

  /// A widget in place of the icon tile, such as a [FincyAppTile].
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Spoken in place of the visible text, for example "Spent 250 rupees at
  /// Swiggy". Defaults to the title, subtitle and trailing text.
  final String? semanticsLabel;

  /// Lines the title may take before it truncates; null lets it wrap (an
  /// address or other text the user must read in full).
  final int? titleMaxLines;

  /// The same for the subtitle.
  final int? subtitleMaxLines;

  /// For a row that opens and closes something under it: whether it is open,
  /// as told to a screen reader. Null for any other row.
  final bool? expanded;

  /// Whether the row holds the current choice, as told to a screen reader.
  /// Null for a row that is not a choice.
  final bool? selected;

  /// A chevron at the end, for a row that opens a page.
  final bool chevron;

  /// Something small under the subtitle, such as a chip.
  final Widget? footer;

  /// For a row with its own buttons in [trailing] or [footer]:
  /// [semanticsLabel] then stands in for the tile and the words only, and the
  /// buttons stay reachable.
  final bool keepChildSemantics;

  /// Screen reader actions on the row's own node, such as a swipe's.
  final Map<CustomSemanticsAction, VoidCallback>? customSemanticsActions;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    Widget spoken(Widget child) =>
        keepChildSemantics ? ExcludeSemantics(child: child) : child;

    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: ControlTokens.rowHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s12),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              if (leading != null) ...[
                spoken(leading!),
                const SizedBox(width: ControlTokens.rowGap),
              ] else if (icon != null) ...[
                FincyAppTile.icon(icon!, color: iconColor),
                const SizedBox(width: ControlTokens.rowGap),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    spoken(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: titleMaxLines,
                            overflow: titleMaxLines == null
                                ? null
                                : TextOverflow.ellipsis,
                            style: text.titleMedium!.copyWith(
                              color: titleColor,
                            ),
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              maxLines: subtitleMaxLines,
                              overflow: subtitleMaxLines == null
                                  ? null
                                  : TextOverflow.ellipsis,
                              style: text.bodySmall!.copyWith(
                                color: colors.soft,
                              ),
                            ),
                        ],
                      ),
                    ),
                    ?footer,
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
              if (chevron) ...[
                const SizedBox(width: Space.s8),
                Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  size: ControlTokens.smallIcon,
                  color: colors.soft,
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
      customSemanticsActions: customSemanticsActions,
      excludeSemantics: semanticsLabel != null && !keepChildSemantics,
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null ? row : InkWell(onTap: onTap, child: row),
      ),
    );
  }
}
