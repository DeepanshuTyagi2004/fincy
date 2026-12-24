import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/tokens.dart';
import 'poster_text.dart';

/// A section title, large and light, with an optional [total] or text action on
/// the right ("See all"). The action is a 48 dp target; a long title wraps.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.actionColor,
    this.total,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'actionLabel and onAction go together',
       );

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// The action's colour; secondary text when null.
  final Color? actionColor;

  /// A formatted figure for the section, such as the day's spend.
  final String? total;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final actionTone = actionColor ?? colors.soft;
    // Large text: title, total and action stack instead of squeezing.
    if (MediaQuery.textScalerOf(context).scale(1) >= TextScaling.stackButtons) {
      return _stacked(context, colors, text, actionTone);
    }
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: FincyType.sized(
                        FincyType.say26,
                        ControlTokens.sectionTitle,
                      ).copyWith(color: colors.text),
                    ),
                  ),
                ),
                if (total != null) ...[
                  const SizedBox(width: Space.s12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: box.maxWidth * SectionHeaderTokens.actionShare,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        total!,
                        style:
                            FincyType.sized(
                              FincyType.body,
                              ControlTokens.sectionTotal,
                            ).copyWith(
                              color: colors.soft,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(width: Space.s12),
            // Not Flexible: that would split the row with the title and leave
            // the action mid-row instead of at the end.
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: Space.minTarget,
                minWidth: Space.minTarget,
                maxWidth: box.maxWidth * SectionHeaderTokens.actionShare,
              ),
              child: InkWell(
                onTap: onAction,
                borderRadius: BorderRadius.circular(Radii.small),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    actionLabel!,
                    style: text.bodyMedium!.copyWith(
                      color: actionTone,
                      decoration: TextDecoration.underline,
                      decorationColor: colors.faint,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stacked(
    BuildContext context,
    FincyColors colors,
    TextTheme text,
    Color actionTone,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: PosterText(
          title,
          style: FincyType.sized(
            FincyType.say26,
            ControlTokens.sectionTitle,
          ).copyWith(color: colors.text),
        ),
      ),
      if (total != null)
        Text(
          total!,
          style: FincyType.sized(FincyType.body, ControlTokens.sectionTotal)
              .copyWith(
                color: colors.soft,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
      if (actionLabel != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(Radii.small),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: Space.minTarget,
                minWidth: Space.minTarget,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  actionLabel!,
                  style: text.bodyMedium!.copyWith(
                    color: actionTone,
                    decoration: TextDecoration.underline,
                    decorationColor: colors.faint,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
