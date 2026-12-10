import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/sorting_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import 'answer_question.dart';

/// The guess on a Just paid card: a lit accent circle with the category icon,
/// a small tag ("Fincy's guess · {why}", or "No guess yet") and the question
/// ("{Category}?", or "What was it?"). [large] is the Full view size.
///
/// A payment that is already sorted (Today's transactions) passes its
/// [sortedCategory]: the block then says "{Category} · sorted by Fincy" (or
/// "by you" with [sortedByYou]) and has no guess tag.
class GuessBlock extends StatelessWidget {
  const GuessBlock({
    super.key,
    required this.question,
    this.large = false,
    this.sortedCategory,
    this.sortedByYou = false,
  });

  final CategoryQuestion question;
  final bool large;
  final String? sortedCategory;
  final bool sortedByYou;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final sorted = sortedCategory;
    final guess = sorted ?? question.guess;
    final tag = guess == null
        ? l10n.justPaidNoGuess
        : l10n.justPaidGuessTag(guessWhy(l10n, question));
    final title = sorted != null
        ? (sortedByYou ? l10n.todaySortedByYou : l10n.todaySortedByFincy)(
            categoryLabel(l10n, sorted),
          )
        : guess == null
        ? l10n.justPaidWhatWasIt
        : l10n.justPaidCategoryQuestion(categoryLabel(l10n, guess));
    final circle = large
        ? SortingTokens.guessCircleLarge
        : SortingTokens.guessCircle;
    return Semantics(
      container: true,
      label: sorted != null ? title : '$tag. $title',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: circle,
              height: circle,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent.withValues(
                  alpha: SortingTokens.accentFillAlpha,
                ),
                border: Border.all(
                  color: colors.accent.withValues(
                    alpha: SortingTokens.circleLineAlpha,
                  ),
                ),
              ),
              child: Icon(
                guess == null
                    ? Icons.help_outline_rounded
                    : categoryIcon(guess),
                color: colors.accent,
                size: large
                    ? SortingTokens.guessIconLarge
                    : SortingTokens.guessIcon,
              ),
            ),
            const SizedBox(width: SortingTokens.guessGap),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (sorted == null)
                    Text(
                      tag.toUpperCase(),
                      style: text.labelSmall!.copyWith(
                        color: colors.text3,
                        letterSpacing: SortingTokens.tagSpacing,
                      ),
                    ),
                  Text(
                    title,
                    style: large ? text.headlineMedium : text.headlineSmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// **Change** (lit), **✓ Yes** (accent outline) and **Split**. 36 dp tall
/// inside a 48 dp target; [large] makes equal 48 dp pills, stacked when the
/// text is big. With no guess "Pick a category" replaces Change and Yes
/// (calls [onChange]).
class AnswerPills extends StatelessWidget {
  const AnswerPills({
    super.key,
    required this.hasGuess,
    required this.onChange,
    required this.onYes,
    this.onSplit,
    this.large = false,
    this.sorted = false,
  });

  final bool hasGuess;
  final VoidCallback onChange;
  final VoidCallback onYes;

  /// Shows the **Split** pill: an icon pill on the Home card, a labelled one
  /// at [large]. Null hides it.
  final VoidCallback? onSplit;
  final bool large;

  /// The payment is already sorted: **Yes** reads "Looks right".
  final bool sorted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final change = _Pill(
      key: const ValueKey('pill-change'),
      label: hasGuess ? l10n.justPaidChange : l10n.justPaidPick,
      onTap: onChange,
      large: large,
    );
    final yes = hasGuess
        ? _Pill(
            key: const ValueKey('pill-yes'),
            label: sorted ? l10n.todayLooksRight : l10n.justPaidYes,
            icon: Icons.check_rounded,
            color: colors.accent,
            onTap: onYes,
            large: large,
          )
        : null;
    final split = onSplit == null
        ? null
        : _Pill(
            key: const ValueKey('pill-split'),
            label: large ? l10n.justPaidSplit : l10n.justPaidSplitThis,
            icon: Icons.call_split_rounded,
            iconOnly: !large,
            onTap: onSplit!,
            large: large,
          );
    if (large) {
      final pills = [change, ?yes, ?split];
      if (MediaQuery.textScalerOf(context).scale(1) >= SortingTokens.bigText) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, pill) in pills.indexed) ...[
              if (i > 0) const SizedBox(height: SortingTokens.fullPillGap),
              pill,
            ],
          ],
        );
      }
      return Row(
        children: [
          for (final (i, pill) in pills.indexed) ...[
            if (i > 0) const SizedBox(width: SortingTokens.fullPillGap),
            Expanded(child: pill),
          ],
        ],
      );
    }
    final big =
        MediaQuery.textScalerOf(context).scale(1) >= SortingTokens.bigText;
    if (big) {
      return Wrap(
        alignment: WrapAlignment.end,
        spacing: SortingTokens.pillGap,
        children: [change, ?yes, ?split],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        change,
        if (yes != null) ...[const SizedBox(width: SortingTokens.pillGap), yes],
        if (split != null) ...[
          const SizedBox(width: SortingTokens.pillGap),
          split,
        ],
      ],
    );
  }
}

/// One pill: a [FincyCard] of the visual height in a taller touch target.
class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.label,
    required this.onTap,
    required this.large,
    this.icon,
    this.color,
    this.iconOnly = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool large;
  final IconData? icon;

  /// Shows only the [icon]; [label] is then the screen-reader label.
  final bool iconOnly;

  /// Set for the accent "Yes" pill.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme.labelLarge!;
    final height = large
        ? SortingTokens.fullPillHeight
        : SortingTokens.pillHeight;
    final style = color == null
        ? null
        : LitStyle(
            top: color!.withValues(alpha: SortingTokens.accentFillAlpha),
            bottom: color!.withValues(alpha: SortingTokens.accentFillAlpha),
            ring: color!.withValues(alpha: SortingTokens.yesLineAlpha),
            edge: colors.litCard.edge.withValues(alpha: 0),
          );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: large
              ? SortingTokens.fullPillHeight
              : SortingTokens.touchHeight,
          minWidth: iconOnly ? SortingTokens.touchHeight : 0,
        ),
        child: Center(
          heightFactor: 1,
          // Compact pills sit side by side, so each hugs its content; large
          // ones fill an equal share of the row or stack full width.
          widthFactor: large ? null : 1,
          child: FincyCard(
            radius: Radii.pill,
            style: style,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Padding(
                padding: iconOnly
                    ? const EdgeInsets.symmetric(
                        horizontal: SortingTokens.pillPadStart,
                      )
                    : const EdgeInsetsDirectional.only(
                        start: SortingTokens.pillPadStart,
                        end: SortingTokens.pillPadEnd,
                      ),
                child: Row(
                  mainAxisSize: large ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: SortingTokens.pillIcon, color: color),
                      if (!iconOnly) const SizedBox(width: Space.s4),
                    ],
                    if (!iconOnly)
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: text.copyWith(
                            color: color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
