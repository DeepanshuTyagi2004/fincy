import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/morph.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'habit_card.dart';
import 'insights_providers.dart';
import 'pattern_rows.dart';

/// The patterns Fincy noticed on this phone in three groups (#96). A new one
/// asks Yes or Not this; a confirmed one is sorting automatically and can be
/// turned off; an insight-only one is a habit row. A group with nothing in it
/// is hidden. Free for everyone (#66).
class PatternsSection extends ConsumerWidget {
  const PatternsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final patterns = ref.watch(patternsProvider);
    final habits = ref.watch(habitCardsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.patternsSubtitle,
          style: FincyType.p.copyWith(color: context.fincyColors.soft),
        ),
        const SizedBox(height: Space.s24),
        MorphSize(
          child: patterns.when(
            // A re-read keeps the last patterns on screen (#115).
            skipLoadingOnReload: true,
            loading: () => SizedBox(
              height: Sizes.emptyCardHeight,
              child: LoadingState(message: l10n.patternsLoading),
            ),
            error: (_, _) => SizedBox(
              height: FrameTokens.posterRoom,
              child: ErrorState(
                title: l10n.patternsErrorTitle,
                message: l10n.patternsErrorMessage,
                actionLabel: l10n.homeErrorRetry,
                onAction: () => ref.invalidate(patternsProvider),
              ),
            ),
            data: (list) {
              if (list.isEmpty && habits.isEmpty) {
                return SizedBox(
                  height: Sizes.emptyCardHeight,
                  child: EmptyState(
                    icon: Icons.auto_awesome_outlined,
                    title: l10n.patternsEmptyTitle,
                    message: l10n.patternsEmptyMessage,
                    flush: true,
                  ),
                );
              }
              return _Groups(list: list, habits: habits);
            },
          ),
        ),
      ],
    );
  }
}

class _Groups extends StatelessWidget {
  const _Groups({required this.list, required this.habits});

  final List<PatternCandidate> list;
  final List<HabitCard> habits;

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
    final groups = <List<Widget>>[
      if (asks.isNotEmpty)
        [
          SectionHeader(
            title: l10n.patternStatusSuggested,
            total: '${asks.length}',
          ),
          for (final c in asks)
            PatternAskCard(key: ValueKey('pattern-${c.id}'), candidate: c),
        ],
      if (auto.isNotEmpty)
        [
          SectionHeader(
            // Confirmed rows sort first: with none shown, all are off.
            title: auto.first.status == PatternStatus.confirmed
                ? l10n.patternsGroupAuto
                : l10n.patternStatusOff,
          ),
          for (final c in auto)
            PatternAutoRow(key: ValueKey('pattern-${c.id}'), candidate: c),
        ],
      if (habits.isNotEmpty)
        [
          SectionHeader(title: l10n.patternsGroupHabits),
          for (final h in habits) HabitRow(h, key: ValueKey(h.key)),
        ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < groups.length; i++) ...[
          if (i > 0) const SizedBox(height: Space.s24),
          ...groups[i],
        ],
      ],
    );
  }
}
