import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart' show stackButtons;
import '../../widgets/fincy_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'pattern_rows.dart';

/// "Your patterns" on Insights (design A, #96): the habits Fincy noticed on
/// this phone in three groups. A new one asks Yes or Not this; a confirmed one
/// is sorting automatically and can be turned off; an insight-only one shows
/// its facts as a tile. A group with nothing in it is hidden. Free for
/// everyone (#66).
///
/// On Insights questions and automatic rows share [limit] rows, questions
/// first, and habit tiles get their own [habitLimit] (#119), with a
/// "View all ›" link beside the title (#98, #109); [PatternsSection.all] is
/// the full list for its own page, where the page bar already holds the title
/// and there is no link.
class PatternsSection extends ConsumerWidget {
  const PatternsSection({super.key, this.limit = homeLimit}) : showTitle = true;

  /// The full list with no title, for [PatternsPage].
  const PatternsSection.all({super.key}) : limit = null, showTitle = false;

  /// Most question and automatic rows Insights shows together before
  /// "View all".
  static const homeLimit = 5;

  /// Most habit tiles Insights shows before "View all", on top of
  /// [homeLimit] (#119).
  static const habitLimit = 4;

  final int? limit;
  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final patterns = ref.watch(patternsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitle) ...[
          SectionHeader(
            title: l10n.patternsTitle,
            actionLabel: l10n.patternsViewAll,
            actionColor: context.fincyColors.accent,
            onAction: () => context.push(Routes.insightsPatterns),
          ),
          const SizedBox(height: Space.s4),
        ],
        Text(
          l10n.patternsSubtitle,
          style: Theme.of(
            context,
          ).textTheme.bodySmall!.copyWith(color: context.fincyColors.text2),
        ),
        const SizedBox(height: Space.s24),
        patterns.when(
          loading: () => SizedBox(
            height: Sizes.emptyCardHeight,
            child: LoadingState(message: l10n.patternsLoading),
          ),
          error: (_, _) => FincyCard(
            child: ErrorState(
              title: l10n.patternsErrorTitle,
              message: l10n.patternsErrorMessage,
              actionLabel: l10n.homeErrorRetry,
              onAction: () => ref.invalidate(patternsProvider),
            ),
          ),
          data: (list) {
            if (list.isEmpty) {
              return FincyCard(
                child: SizedBox(
                  height: Sizes.emptyCardHeight,
                  child: EmptyState(
                    icon: Icons.auto_awesome_outlined,
                    title: l10n.patternsEmptyTitle,
                    message: l10n.patternsEmptyMessage,
                  ),
                ),
              );
            }
            return _Groups(list: list, limit: limit);
          },
        ),
      ],
    );
  }
}

class _Groups extends StatelessWidget {
  const _Groups({required this.list, required this.limit});

  final List<PatternCandidate> list;
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    List<PatternCandidate> pick(Set<PatternStatus> statuses) => [
      for (final c in list)
        if (statuses.contains(c.status)) c,
    ];
    final asks = pick({PatternStatus.suggested});
    // Applied ones first, switched-off ones after.
    final auto = pick({PatternStatus.confirmed, PatternStatus.off})
      ..sort((a, b) => a.status.index.compareTo(b.status.index));
    final habits = pick({PatternStatus.insight});
    final cap = limit;
    // Questions and automatic rows share the cap; habits have their own.
    final shownAsks = cap == null ? asks : asks.take(cap).toList();
    final shownAuto = cap == null
        ? auto
        : auto.take(cap - shownAsks.length).toList();
    final shownHabits = cap == null
        ? habits
        : habits.take(PatternsSection.habitLimit).toList();
    final groups = <Widget>[
      if (shownAsks.isNotEmpty)
        _Group(
          label: l10n.patternStatusSuggested,
          count: asks.length,
          child: PatternCardStack(
            cards: [
              for (final c in shownAsks)
                PatternAskCard(key: ValueKey('pattern-${c.id}'), candidate: c),
            ],
          ),
        ),
      if (shownAuto.isNotEmpty)
        _Group(
          label: l10n.patternsGroupAuto,
          child: PatternCardStack(
            cards: [
              for (final c in shownAuto)
                PatternAutoRow(key: ValueKey('pattern-${c.id}'), candidate: c),
            ],
          ),
        ),
      if (shownHabits.isNotEmpty)
        _Group(label: l10n.patternsGroupHabits, child: _HabitGrid(shownHabits)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < groups.length; i++) ...[
          if (i > 0) const SizedBox(height: Space.s24),
          groups[i],
        ],
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.label, required this.child, this.count});

  final String label;
  final int? count;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PatternGroupLabel(label: label, count: count),
      child,
    ],
  );
}

/// Habit tiles two to a row; one to a row at large text, where a tile would
/// be too narrow for its sentence.
class _HabitGrid extends StatelessWidget {
  const _HabitGrid(this.habits);

  final List<PatternCandidate> habits;

  @override
  Widget build(BuildContext context) {
    final columns = stackButtons(context) ? 1 : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < habits.length; i += columns) ...[
          if (i > 0) const SizedBox(height: Space.s12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + columns; j++) ...[
                  if (j > i) const SizedBox(width: Space.s12),
                  Expanded(
                    child: j < habits.length
                        ? HabitTile(
                            key: ValueKey('pattern-${habits[j].id}'),
                            candidate: habits[j],
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
