import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/glass_panel.dart';
import 'data_pages.dart' show milestoneTitle;
import 'ledger_insights.dart';

/// The line under the plan pills: how this month stands against the budget,
/// or, with no budget set, a sentence for the money personality. Worked out on
/// the phone from the ledger.
String moodLine(
  AppLocalizations l10n, {
  required List<LedgerEntry> entries,
  required int budget,
  required DateTime now,
  required MoneyPersonality personality,
}) {
  if (budget > 0) {
    final left = budget - monthSpend(entries, now);
    final amount = formatRupees(Paise(left.abs()));
    return left >= 0
        ? l10n.profileMoodUnder(amount)
        : l10n.profileMoodOver(amount);
  }
  return switch (personality) {
    MoneyPersonality.gettingStarted => l10n.profileMoodStarting,
    MoneyPersonality.steadySaver => l10n.profileMoodSaver,
    MoneyPersonality.balanced => l10n.profileMoodBalanced,
    MoneyPersonality.tightMonth => l10n.profileMoodTight,
    MoneyPersonality.overspender => l10n.profileMoodOver2,
  };
}

/// A section title with an optional hint on the right (prototype `pHead`).
class StripHead extends StatelessWidget {
  const StripHead({super.key, required this.title, this.hint});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return Padding(
      padding: const EdgeInsets.only(
        top: Space.s24,
        bottom: Space.s8,
        left: Space.s8,
        right: Space.s8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Semantics(
              header: true,
              child: Text(title, style: text.titleMedium),
            ),
          ),
          if (hint != null) ...[
            const SizedBox(width: Space.s12),
            Flexible(
              child: Text(
                hint!,
                textAlign: TextAlign.end,
                style: text.bodySmall!.copyWith(color: colors.text3),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Days under budget, one dot column per month (the last [yearMonths]); the
/// current month is lit in the accent. Tapping opens the year page.
class YearStrip extends StatelessWidget {
  const YearStrip({super.key, required this.data, required this.onTap});

  final YearData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final rows = ProfileTokens.stripRows;
    final lit = [
      for (final m in data.months)
        () {
          final tracked = m.days
              .where((d) => d == DayState.under || d == DayState.over)
              .length;
          if (tracked == 0) return 0;
          final under = m.days.where((d) => d == DayState.under).length;
          return under == 0 ? 0 : (under * rows / tracked).ceil();
        }(),
    ];
    final last = data.months.length - 1;
    return Semantics(
      button: true,
      label: l10n.profileYearStripLabel,
      excludeSemantics: true,
      child: _TapPanel(
        onTap: onTap,
        padding: const EdgeInsets.all(Space.s16),
        child: LayoutBuilder(
          builder: (context, box) {
            // Each month is [stripCols] dot columns wide, spread to fill the
            // card (no dead band either side), never wider than stripStep.
            const r = ProfileTokens.stripRadius;
            final cols = data.months.length * ProfileTokens.stripCols;
            final step = ((box.maxWidth - 2 * r) / (cols - 1)).clamp(
              0.0,
              ProfileTokens.stripStep,
            );
            // A month's label sits under the middle of its dot columns.
            final labelWidth = (ProfileTokens.stripCols - 1) * step + 2 * r;
            Widget label(int i, int month, int year) => SizedBox(
              width: i == last
                  ? labelWidth
                  : ProfileTokens.stripCols * step,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: SizedBox(
                  width: labelWidth,
                  child: Text(
                    DateFormat.MMM(
                      locale,
                    ).format(DateTime.utc(year, month)).characters.first,
                    textAlign: TextAlign.center,
                    style: text.labelSmall!.copyWith(
                      color: i == last ? colors.accent : colors.text3,
                      fontWeight: i == last ? FontWeight.w600 : null,
                    ),
                  ),
                ),
              ),
            );
            return Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DotMatrix.bars(
                      lit,
                      semanticsLabel: '',
                      rows: rows,
                      cols: ProfileTokens.stripCols,
                      accentIndex: last,
                      step: step,
                      radius: r,
                    ),
                    const SizedBox(height: Space.s8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final (i, m) in data.months.indexed)
                          label(i, m.month, m.year),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Four milestone tiles: done ones first, then those under way. A tick marks
/// a finished one, a lock one still to earn. Tapping opens the page.
class MilestoneStrip extends StatelessWidget {
  const MilestoneStrip({super.key, required this.states, required this.onTap});

  final List<MilestoneState> states;
  final VoidCallback onTap;

  static const int shown = 4;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final sorted = [
      ...states.where((m) => m.done),
      ...states.where((m) => !m.done && m.started),
      ...states.where((m) => !m.done && !m.started),
    ].take(shown).toList();
    return Semantics(
      button: true,
      label: l10n.profileMilestonesHead,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          // Four across when each tile still fits a word at this text size,
          // else two by two.
          final minWidth = MediaQuery.textScalerOf(
            context,
          ).scale(ProfileTokens.milestoneMinWidth);
          final fourAcross =
              (box.maxWidth - Space.s8 * 3) / 4 >= minWidth;
          final columns = fourAcross ? 4 : 2;
          Widget tile(MilestoneState m) => _TapPanel(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s8,
              vertical: Space.s12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: m.done ? colors.accent : colors.surface2,
                  ),
                  child: SizedBox.square(
                    dimension: ProfileTokens.milestoneBadge,
                    child: Icon(
                      m.done ? Icons.check_rounded : Icons.lock_outline,
                      size: Sizes.tileIcon,
                      color: m.done ? colors.onAccent : colors.text3,
                    ),
                  ),
                ),
                const SizedBox(height: Space.s8),
                Text(
                  milestoneTitle(l10n, m.milestone),
                  textAlign: TextAlign.center,
                  style: text.labelSmall!.copyWith(
                    color: m.done ? colors.text : colors.text3,
                  ),
                ),
              ],
            ),
          );
          // Tiles in a row share the tallest one's height, so a title that
          // wraps to three lines does not leave its neighbours short.
          return Column(
            children: [
              for (var start = 0; start < sorted.length; start += columns) ...[
                if (start > 0) const SizedBox(height: Space.s8),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = start; i < start + columns; i++) ...[
                        if (i > start) const SizedBox(width: Space.s8),
                        Expanded(
                          child: i < sorted.length
                              ? tile(sorted[i])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// A glass panel with a pressed ink, drawn above the glass fill.
class _TapPanel extends StatelessWidget {
  const _TapPanel({
    required this.onTap,
    required this.padding,
    required this.child,
  });

  final VoidCallback onTap;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => GlassPanel(
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}
