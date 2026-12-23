import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/silk.dart';
import '../../widgets/states.dart';
import '../transaction/transaction_row.dart';
import 'link_suggestion_card.dart';
import 'linked_providers.dart';

/// Every group of payments still waiting for an answer, newest first, one
/// deck card each (#105); an answered one leaves the list.
class LinkedSuggestionsPage extends ConsumerWidget {
  const LinkedSuggestionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final all = ref.watch(linkSuggestionsProvider);
    // The groups already counted once: one row each, on their net.
    final counted = [
      for (final e in ref.watch(ledgerProvider).value ?? const <LedgerEntry>[])
        if (e.groupStatus == GroupStatus.clubbed &&
            e.groupRole == GroupRole.anchor)
          e,
    ];
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.linkedGroupTitle),
          Expanded(
            child: all.whenKept(
              loading: () => LoadingState(message: l10n.homeLoading),
              error: (_, _) => ErrorState(
                title: l10n.homeErrorTitle,
                message: l10n.homeErrorMessage,
                actionLabel: l10n.homeErrorRetry,
                onAction: () => ref.invalidate(linkSuggestionsProvider),
                pinAction: true,
              ),
              data: (groups) => groups.isEmpty && counted.isEmpty
                  ? _Nothing(onSee: () => context.push(Routes.transactions))
                  : _list(context, ref, groups, counted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(
    BuildContext context,
    WidgetRef ref,
    List<LinkSuggestion> groups,
    List<LedgerEntry> counted,
  ) {
    final l10n = AppLocalizations.of(context);
    final links = linkedCounts(ref.watch(ledgerProvider).value ?? const []);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        Space.screen,
        Space.s8,
        Space.screen,
        FincyContentInset.of(context) + Space.s16,
      ),
      children: [
        if (groups.isNotEmpty) ...[
          _Waiting(count: groups.length),
          const SizedBox(height: Space.s16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.s12,
              children: [
                for (final s in groups)
                  SizedBox(
                    // The next card peeks in from the edge.
                    width:
                        MediaQuery.sizeOf(context).width -
                        Space.screen * 2 -
                        (groups.length > 1 ? Space.s48 : 0),
                    child: LinkDeckCard(key: ValueKey(s.id), suggestion: s),
                  ),
              ],
            ),
          ),
        ],
        if (counted.isNotEmpty) ...[
          const SizedBox(height: Space.s32),
          SectionHeader(title: l10n.linkedCountedAsOne),
          const SizedBox(height: Space.s8),
          for (final e in counted)
            TransactionRow(
              entry: e,
              now: ref.watch(nowProvider),
              linkedCount: links[e.groupId],
              swipeToSplit: false,
            ),
        ],
      ],
    );
  }
}

/// How many sets wait, on silk, and the way into the review.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final ink = _onSilk(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: Silk(
        cover: true,
        child: Padding(
          padding: const EdgeInsets.all(Space.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.linkedSetsLookOne(count),
                  style: text.headlineMedium!.copyWith(color: ink),
                ),
              ),
              const SizedBox(height: Space.s8),
              Text(
                l10n.linkedTotalsWait,
                style: text.bodyMedium!.copyWith(color: ink),
              ),
              const SizedBox(height: Space.s32),
              FincyButton(
                key: const ValueKey('link-review'),
                label: l10n.linkedReviewThem,
                onPressed: () => context.push(Routes.linkedReview),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nothing to decide and nothing counted as one.
class _Nothing extends StatelessWidget {
  const _Nothing({required this.onSee});

  final VoidCallback onSee;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final ink = _onSilk(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.screen,
        Space.s8,
        Space.screen,
        FincyContentInset.of(context) + Space.s16,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card),
        child: Silk(
          cover: true,
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.all(Space.screen),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        l10n.linkedNoSuggestions,
                        style: text.headlineMedium!.copyWith(color: ink),
                      ),
                      const SizedBox(height: Space.s12),
                      Text(
                        l10n.linkedAsksHere,
                        style: text.bodyMedium!.copyWith(color: ink),
                      ),
                      const SizedBox(height: Space.s24),
                      FincyButton(
                        label: l10n.linkedSeeAllPayments,
                        onPressed: onSee,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The ink on the plain silk.
Color _onSilk(BuildContext context) =>
    Theme.of(context).brightness == Brightness.light
    ? Pigments.onDeep
    : Pigments.onBright;
