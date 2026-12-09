import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../transaction/transaction_row.dart';
import 'link_suggestion_card.dart';
import 'linked_providers.dart';

/// One group of linked payments (#105): the person, the net, every payment as
/// its own row (a tap opens that payment), and the answer to give. A
/// suggestion offers Club and Keep separate; a clubbed group offers Unclub.
class LinkedGroupPage extends ConsumerWidget {
  const LinkedGroupPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final group = ref.watch(linkedGroupProvider(id));
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.linkedGroupTitle),
          Expanded(
            child: group.when(
              loading: () => LoadingState(message: l10n.homeLoading),
              error: (_, _) => ErrorState(
                title: l10n.homeErrorTitle,
                message: l10n.homeErrorMessage,
                actionLabel: l10n.homeErrorRetry,
                onAction: () => ref.invalidate(linkedGroupProvider(id)),
                pinAction: true,
              ),
              data: (g) => g == null
                  ? ErrorState(
                      title: l10n.linkedNotFoundTitle,
                      message: l10n.linkedNotFoundMessage,
                      actionLabel: l10n.notFoundAction,
                      onAction: () => context.go(Routes.home),
                      pinAction: true,
                    )
                  : _Body(group: g, now: ref.watch(nowProvider)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.group, required this.now});

  final LinkSuggestion group;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final status = group.members.first.groupStatus;
    final card = switch (status) {
      GroupStatus.clubbed => _ClubbedCard(group: group, now: now),
      null => _SeparateCard(group: group, now: now),
      // A suggestion is the same card as on Home: tick, then Club.
      GroupStatus.suggested => LinkSuggestionCard(
        suggestion: group,
        onClub: (ids) => answerLink(
          context,
          ref,
          (e) => e.clubGroup(group.id, memberTxnIds: ids),
        ),
        onKeepSeparate: () =>
            answerLink(context, ref, (e) => e.keepSeparate(group.id)),
      ),
    };
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.screen,
        Space.s16,
        Space.screen,
        FincyContentInset.of(context) + Space.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Entrance(index: 0, child: card),
          if (status != null) ...[
            const SizedBox(height: Space.s12),
            Text(
              status == GroupStatus.clubbed
                  ? l10n.linkedClubbedNote
                  : l10n.linkedSuggestedNote,
              textAlign: TextAlign.center,
              style: text.bodySmall!.copyWith(color: context.fincyColors.text2),
            ),
          ],
        ],
      ),
    );
  }
}

/// A group the user kept separate or unclubbed: its payments, each on its own,
/// and nothing to answer.
class _SeparateCard extends StatelessWidget {
  const _SeparateCard({required this.group, required this.now});

  final LinkSuggestion group;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LinkCardShell(
      tag: l10n.txnTypeLinked(group.members.length),
      title: group.counterparty,
      semantics: l10n.linkedCardSemantics(
        group.counterparty,
        group.members.length,
      ),
      children: [
        LinkRail(
          rows: [
            for (final m in group.members)
              TransactionRow(
                key: ValueKey('linked-member-${m.id}'),
                entry: ownEntry(m),
                now: now,
              ),
          ],
        ),
      ],
    );
  }
}

/// A clubbed group (#112): every payment as its own row (a tap opens it) with
/// a button to take it out, the net, Unclub and Add payment.
class _ClubbedCard extends ConsumerWidget {
  const _ClubbedCard({required this.group, required this.now});

  final LinkSuggestion group;
  final DateTime now;

  Set<int> get _ids => {for (final m in group.members) m.id};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return LinkCardShell(
      tag: l10n.linkedTagClubbed(
        group.members.length,
        linkSpanDays(group.members),
      ),
      title: group.counterparty,
      semantics: l10n.linkedCardSemantics(
        group.counterparty,
        group.members.length,
      ),
      children: [
        LinkRail(
          rows: [
            for (final m in group.members)
              Row(
                children: [
                  Expanded(
                    child: TransactionRow(
                      key: ValueKey('linked-member-${m.id}'),
                      entry: ownEntry(m),
                      now: now,
                      compactDate: true,
                    ),
                  ),
                  IconButton(
                    key: ValueKey('link-remove-${m.id}'),
                    tooltip: l10n.linkedRemovePayment,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: Space.minTarget,
                      minHeight: Space.minTarget,
                    ),
                    icon: Icon(
                      Icons.close,
                      size: PatternTokens.closeIconSize + 4,
                      color: context.fincyColors.text3,
                    ),
                    onPressed: () => answerLink(
                      context,
                      ref,
                      (e) => e.editGroup(
                        group.id,
                        memberTxnIds: _ids..remove(m.id),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: Space.s12),
        LinkedNetReadout(net: group.net, direction: group.netDirection),
        LinkActions(
          ghost: LinkGhostButton(
            key: const ValueKey('link-unclub'),
            label: l10n.linkedUnclub,
            onTap: () => answerLink(context, ref, (e) => e.unclub(group.id)),
          ),
          pill: LinkPillButton(
            key: const ValueKey('link-add'),
            label: l10n.linkedAddPayment,
            icon: Icons.add,
            onTap: () => _add(context, ref),
          ),
        ),
      ],
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final picked = await showFincyBottomSheet<int>(
      context,
      title: AppLocalizations.of(context).linkedAddTitle,
      builder: (_) => _Candidates(groupId: group.id),
    );
    if (picked == null || !context.mounted) return;
    await answerLink(
      context,
      ref,
      (e) => e.editGroup(group.id, memberTxnIds: {..._ids, picked}),
    );
  }
}

/// The payments the sheet offers; a tap returns its id.
class _Candidates extends ConsumerWidget {
  const _Candidates({required this.groupId});

  final int groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final list = ref.watch(groupCandidatesProvider(groupId)).value;
    if (list == null) return LoadingState(message: l10n.homeLoading);
    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Text(
          l10n.linkedAddNone,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: colors.text2),
        ),
      );
    }
    return Column(
      children: [
        for (final c in list)
          Semantics(
            button: true,
            label: l10n.linkedAddSemantics,
            child: InkWell(
              key: ValueKey('link-candidate-${c.id}'),
              onTap: () => Navigator.of(context).pop(c.id),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Space.minTarget),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatIstDate(c.occurredAt),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    AmountText(
                      c.amount,
                      size: AmountSize.small,
                      sign: c.direction == Direction.credit
                          ? AmountSign.income
                          : AmountSign.spend,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
