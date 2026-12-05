import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';

/// Share of the row the trailing amount may take before it scales down.
const double _trailingShare = .45;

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
    this.trailing,
    this.onTap,
    this.semanticsLabel,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Spoken in place of the visible text, for example "Spent 250 rupees at
  /// Swiggy". Defaults to the title, subtitle and trailing text.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;

    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s12),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              if (icon != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface2,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.line),
                  ),
                  child: SizedBox.square(
                    dimension: 46,
                    child: Icon(icon, color: colors.text, size: 20),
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
                      maxLines: 1,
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
                    maxWidth: box.maxWidth * _trailingShare,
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
      excludeSemantics: semanticsLabel != null,
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null ? row : InkWell(onTap: onTap, child: row),
      ),
    );
  }
}
