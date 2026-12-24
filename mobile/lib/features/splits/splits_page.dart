import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/catch_up.dart';
import '../../app/refresh_actions.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/list_search.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'balance_rows.dart';
import 'group_avatar.dart';
import 'invites_card.dart';
import 'pending_people.dart';
import 'split_drawer.dart';
import 'split_form.dart' show SplitNewArgs;
import 'split_snapshot.dart';
import 'splits_data.dart';
import 'splits_models.dart';
import 'splits_overview.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// Sizes of the group covers in the tab's row.
const double _coverWidth = 170;
const double _coverHeight = 196;

/// The Splits tab: the biggest thing owed to you, the groups under their
/// covers and everyone else. Groups and balances come from the server; people
/// not on Fincy yet are read from this device.
class SplitsPage extends ConsumerWidget {
  const SplitsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final data = SplitsData.watch(ref);
    final pending = data.pending;
    // Opening Splits fills the saved copy the next popup draws from.
    ref.listen(splitDataProvider, (_, _) {});

    final Widget body;
    if (!pending.hasValue) {
      body = pending.hasError
          ? ErrorState(
              title: l10n.splitsErrorTitle,
              message: l10n.splitsErrorMessage,
              actionLabel: l10n.splitsErrorRetry,
              onAction: () => ref.invalidate(pendingPeopleProvider),
            )
          : LoadingState(message: l10n.splitsLoading);
    } else if (!data.serverLoaded && pending.requireValue.members.isEmpty) {
      // Nothing on this device to show on its own.
      body = data.serverError == null
          ? LoadingState(message: l10n.splitsLoading)
          : networkErrorStateFor(
              data.serverError!,
              onRetry: () => refreshSplits(ref),
              fallbackTitle: l10n.splitsErrorTitle,
              fallbackMessage: l10n.splitsErrorMessage,
            );
    } else {
      body = _Content(data: data);
    }

    return Column(
      children: [
        FincyScreenHeader(
          root: true,
          title: l10n.tabSplits,
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FincyIconButton(
                key: const ValueKey('groups-new-action'),
                icon: Icons.group_add_outlined,
                label: l10n.splitsNewGroup,
                onPressed: () => context.push(Routes.groupNew),
              ),
              FincyIconButton(
                icon: Icons.add_rounded,
                label: l10n.splitsAdd,
                onPressed: () => showSplitDrawer(context, const SplitNewArgs()),
              ),
            ],
          ),
        ),
        Expanded(
          child: Morph(
            fill: true,
            child: KeyedSubtree(
              key: ValueKey(body.runtimeType),
              child: body is _Content
                  ? ScrollEdgeFade(child: body)
                  // Centred in what the floating nav bar leaves visible.
                  : Padding(
                      padding: EdgeInsets.only(
                        bottom: FincyContentInset.of(context),
                      ),
                      child: body,
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({required this.data});

  final SplitsData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final groups = data.groups.value;
    final balances = data.balances.value;
    final pending = data.pending.requireValue;
    // Only the device part loaded: its people, with the note above.
    final deviceOnly = groups == null || balances == null;
    final people = openPeople(l10n, data.shownBreakdown, pending);
    // The biggest thing owed to you leads; else the biggest you owe.
    final lead =
        people.where((p) => p.net > 0).firstOrNull ??
        people.where((p) => p.net < 0).firstOrNull;
    final others = [
      for (final p in people)
        if (p != lead) p,
    ];
    final empty =
        !deviceOnly &&
        groups.isEmpty &&
        balances.isEmpty &&
        pending.members.isEmpty;
    // One search over the group cards and the rows under them.
    final entries = <Object>[...?groups, ...others];
    String searchText(Object e) => switch (e) {
      final Group g => [
        g.name,
        l10n.splitsMembersCount(g.memberCount),
        if (data.shownBreakdown case final breakdown?)
          groupBalanceLabel(l10n, breakdown, g.id),
      ].join(' '),
      _ => personSearchText(l10n, e as OpenPerson),
    };

    return FincyRefresh(
      onRefresh: () async {
        refreshSplits(ref);
        await ref.read(catchUpProvider).pull();
      },
      onHardRefresh: () => hardRefreshWithNote(context, ref),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          Space.screen,
          Space.s8,
          Space.screen,
          FincyContentInset.of(context) + Space.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const InvitesRow(),
            Reveal(
              child: !deviceOnly && !data.breakdown.hasError
                  ? null
                  : Morph(
                      child: KeyedSubtree(
                        key: ValueKey(deviceOnly),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (deviceOnly) ...[
                              Text(
                                data.serverError == null
                                    ? l10n.splitsLoading
                                    : l10n.splitsDeviceOnlyNote,
                                style: text.bodyMedium!.copyWith(
                                  color: colors.text2,
                                ),
                              ),
                              if (data.serverError != null) ...[
                                const SizedBox(height: Space.s16),
                                ServerPartNotice(
                                  error: data.serverError!,
                                  onRetry: () => refreshSplits(ref),
                                ),
                              ],
                              const SizedBox(height: Space.s16),
                            ] else if (data.breakdown.hasError) ...[
                              ServerPartNotice(
                                error: data.breakdown.error!,
                                onRetry: () => refreshSplits(ref),
                              ),
                              const SizedBox(height: Space.s16),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
            Morph(
              child: KeyedSubtree(
                key: ValueKey(empty),
                child: empty
                    ? const _Empty()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Reveal(
                            child: lead == null ? null : _Lead(person: lead),
                          ),
                          if (entries.length >= ListSearch.defaultMinimum)
                            const SizedBox(height: Space.s16),
                          ListSearch<Object>(
                            key: const ValueKey('splits-search'),
                            items: entries,
                            text: searchText,
                            builder: (context, shown) {
                              final searching = !identical(shown, entries);
                              final shownGroups = shown
                                  .whereType<Group>()
                                  .toList();
                              final shownPeople = shown
                                  .whereType<OpenPerson>()
                                  .toList();
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (groups != null &&
                                      (!searching || shownGroups.isNotEmpty))
                                    ..._groupSection(context, shownGroups),
                                  if (!searching || shownPeople.isNotEmpty) ...[
                                    const SizedBox(height: Space.s24),
                                    SectionHeader(
                                      title: l10n.splitsEveryoneElse,
                                      actionLabel: l10n.splitsOverview,
                                      onAction: () =>
                                          context.push(Routes.splitsOverview),
                                    ),
                                    if (others.isEmpty &&
                                        lead == null &&
                                        !deviceOnly)
                                      Text(
                                        l10n.splitsOverviewEmpty,
                                        style: text.bodyMedium!.copyWith(
                                          color: colors.text2,
                                        ),
                                      ),
                                    for (final p in shownPeople)
                                      PersonBalanceRow(
                                        key: ValueKey('balance-row-${p.id}'),
                                        person: p,
                                      ),
                                  ],
                                ],
                              );
                            },
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _groupSection(BuildContext context, List<Group> groups) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final breakdown = data.shownBreakdown;
    return [
      const SizedBox(height: Space.s24),
      SectionHeader(
        title: l10n.splitsGroups,
        actionLabel: groups.isEmpty ? null : l10n.splitsNewGroup,
        onAction: groups.isEmpty ? null : () => context.push(Routes.groupNew),
      ),
      const SizedBox(height: Space.s8),
      if (groups.isEmpty) ...[
        Text(
          l10n.splitsGroupsEmpty,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: colors.text2),
        ),
        const SizedBox(height: Space.s12),
        FincyButton(
          key: const ValueKey('groups-empty-new'),
          label: l10n.splitsNewGroup,
          icon: Icons.group_add_outlined,
          kind: FincyButtonKind.outline,
          onPressed: () => context.push(Routes.groupNew),
        ),
      ] else
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, g) in groups.indexed) ...[
                  if (i > 0) const SizedBox(width: Space.s12),
                  _GroupCard(
                    group: g,
                    balance: breakdown == null
                        ? null
                        : groupBalanceLabel(l10n, breakdown, g.id),
                  ),
                ],
              ],
            ),
          ),
        ),
    ];
  }
}

/// One group under its cover: its name, how many are in it and your balance.
class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group, required this.balance});

  final Group group;

  /// Null while the server's numbers are not there: nothing is shown.
  final String? balance;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return Semantics(
      button: true,
      container: true,
      child: GroupCover(
        key: ValueKey('group-card-${group.id}'),
        art: GroupArt(groupId: group.id, photoFileId: group.photoFileId),
        width: _coverWidth * scale.clamp(1, SplitsTokens.coverMaxScale),
        height: _coverHeight,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => context.push(Routes.groupOf(group.id)),
            child: Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: _coverHeight - 2 * Space.s16,
                  minWidth: double.infinity,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      maxLines: SplitsTokens.nameLines,
                      overflow: TextOverflow.ellipsis,
                      style: FincyType.heading,
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      l10n.splitsMembersCount(group.memberCount),
                      style: FincyType.s,
                    ),
                    if (balance != null) Text(balance!, style: FincyType.s),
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

/// The biggest open balance on silk, with what to do about it.
class _Lead extends ConsumerWidget {
  const _Lead({required this.person});

  final OpenPerson person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    void history() => context.push(Routes.personOf(person.id));
    return AskingCard(
      key: ValueKey('balance-row-${person.id}'),
      minHeight: 0,
      header: Row(
        children: [
          OnAskCard(
            child: PersonOrb(
              id: person.id,
              name: person.name,
              size: SplitsTokens.rowOrb,
            ),
          ),
          const SizedBox(width: Space.s12),
          Expanded(child: Text(person.name, style: FincyType.heading)),
        ],
      ),
      title: balanceSentence(l10n, person),
      figure: AskFigure(
        line: person.net > 0 ? l10n.splitsOwesYou : l10n.splitsYouOweThem,
        amount: plainRupees(person.net),
      ),
      body: person.reason,
      actions: [
        AskingButton(
          label: l10n.splitsSettleUp,
          filled: true,
          onPressed: () => context.push(Routes.settleOf(person.id)),
        ),
        AskingButton(label: l10n.splitsHistory, onPressed: history),
      ],
    );
  }
}

/// No groups and nothing owed: what Splits does and the ways in.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s48),
        Semantics(
          header: true,
          child: Text(
            l10n.splitsEmptyTitle,
            style: FincyType.say48.copyWith(color: colors.text),
          ),
        ),
        const SizedBox(height: Space.s16),
        Text(
          l10n.splitsEmptyMessage,
          style: FincyType.body.copyWith(color: colors.text2),
        ),
        const SizedBox(height: Space.s24),
        ListRow(
          key: const ValueKey('splits-empty-split'),
          icon: Icons.call_split_rounded,
          title: l10n.splitsEmptyAction,
          subtitle: l10n.splitsEmptySplitSub,
          chevron: true,
          onTap: () => showSplitDrawer(context, const SplitNewArgs()),
        ),
        ListRow(
          key: const ValueKey('groups-empty-new'),
          icon: Icons.group_add_outlined,
          title: l10n.splitsNewGroup,
          subtitle: l10n.splitsEmptyGroupSub,
          chevron: true,
          onTap: () => context.push(Routes.groupNew),
        ),
        ListRow(
          icon: Icons.card_giftcard_rounded,
          title: l10n.splitsEmptyInviteTitle,
          subtitle: l10n.splitsEmptyInviteSub,
          chevron: true,
          onTap: () => context.push(Routes.invite),
        ),
      ],
    );
  }
}
