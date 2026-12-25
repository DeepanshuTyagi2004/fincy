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
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/list_search.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'balance_rows.dart';
import 'group_avatar.dart';
import 'pending_people.dart';
import 'split_math.dart' show openPaise;
import 'splits_data.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// Who owes whom: where you stand overall, then every open balance by person
/// or by group. Server numbers, plus the people kept on this phone.
class SplitsOverviewPage extends ConsumerStatefulWidget {
  const SplitsOverviewPage({super.key});

  @override
  ConsumerState<SplitsOverviewPage> createState() => _SplitsOverviewPageState();
}

class _SplitsOverviewPageState extends ConsumerState<SplitsOverviewPage> {
  /// People first.
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = SplitsData.watch(ref);
    final pending = data.pending;

    final Widget body;
    if (!pending.hasValue ||
        (!data.serverLoaded && pending.requireValue.members.isEmpty)) {
      body = pending.hasError || data.serverError != null
          ? networkErrorStateFor(
              data.serverError ?? pending.error!,
              onRetry: () {
                ref.invalidate(pendingPeopleProvider);
                refreshSplits(ref);
              },
              fallbackTitle: l10n.splitsErrorTitle,
              fallbackMessage: l10n.splitsErrorMessage,
            )
          : LoadingState(message: l10n.splitsLoading);
    } else {
      body = FincyRefresh(
        onRefresh: () async {
          refreshSplits(ref);
          await ref.read(catchUpProvider).pull();
        },
        onHardRefresh: () => hardRefreshWithNote(context, ref),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            PinnedBody.cardSide,
            Space.s8,
            PinnedBody.cardSide,
            FincyContentInset.of(context) + Space.s24,
          ),
          child: _content(data, pending.requireValue),
        ),
      );
    }

    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(title: l10n.splitsOverview),
          Expanded(
            child: Morph(
              fill: true,
              child: KeyedSubtree(key: ValueKey(body.runtimeType), child: body),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(SplitsData data, PendingState pending) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final groups = data.groups.value;
    final deviceOnly = groups == null || data.balances.value == null;
    final breakdown = data.shownBreakdown;
    final people = openPeople(l10n, breakdown, pending);
    final tab = deviceOnly ? 0 : _tab;

    final Widget? notice;
    if (breakdown != null) {
      notice = null;
    } else if (deviceOnly) {
      notice = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            data.serverError == null
                ? l10n.splitsLoading
                : l10n.splitsDeviceOnlyNote,
            style: text.bodyMedium!.copyWith(color: colors.text2),
          ),
          if (data.serverError != null) ...[
            const SizedBox(height: Space.s16),
            ServerPartNotice(
              error: data.serverError!,
              onRetry: () => refreshSplits(ref),
            ),
          ],
        ],
      );
    } else {
      notice = data.breakdown.error == null
          ? Text(
              l10n.splitsLoading,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            )
          : ServerPartNotice(
              error: data.breakdown.error!,
              onRetry: () => refreshSplits(ref),
            );
    }

    return CardLed(
      card: _Total(data: data),
      children: [
        const SizedBox(height: Space.s16),
        Reveal(
          child: notice == null
              ? null
              : Morph(
                  child: KeyedSubtree(
                    key: ValueKey((deviceOnly, notice.runtimeType)),
                    child: notice,
                  ),
                ),
        ),
        Reveal(
          child: deviceOnly
              ? null
              : FincySegmented(
                  keyPrefix: 'splits-tab',
                  labels: [l10n.splitsPeople, l10n.splitsGroups],
                  selected: tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
        ),
        const SizedBox(height: Space.s8),
        Morph(
          child: KeyedSubtree(
            key: ValueKey(tab),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: tab == 0
                  ? _people(people, loaded: breakdown != null)
                  : _groups(groups!, breakdown),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _people(List<OpenPerson> people, {required bool loaded}) {
    final l10n = AppLocalizations.of(context);
    if (people.isEmpty) {
      return [
        if (loaded)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s16),
            child: Text(
              l10n.splitsOverviewEmpty,
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                color: context.fincyColors.text2,
              ),
            ),
          ),
      ];
    }
    return [
      ListSearch<OpenPerson>(
        items: people,
        text: (p) => personSearchText(l10n, p),
        builder: (context, shown) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _peopleRows(shown),
        ),
      ),
    ];
  }

  List<Widget> _peopleRows(List<OpenPerson> people) {
    final l10n = AppLocalizations.of(context);
    final collect = [
      for (final p in people)
        if (p.net > 0) p,
    ];
    final pay = [
      for (final p in people)
        if (p.net < 0) p,
    ];
    final even = [
      for (final p in people)
        if (p.net == 0) p,
    ];
    return [
      for (final (title, list) in [
        (l10n.splitsToCollect, collect),
        (l10n.splitsToPay, pay),
        (l10n.splitsBalancesCancelOut, even),
      ])
        if (list.isNotEmpty) ...[
          const SizedBox(height: Space.s16),
          SectionHeader(title: title),
          for (final p in list)
            PersonBalanceRow(
              key: ValueKey('balance-row-${p.id}'),
              person: p,
              detailed: true,
              action: p.net < 0
                  ? FincyButton(
                      key: ValueKey('overview-settle-${p.id}'),
                      label: l10n.splitsSettleUp,
                      kind: FincyButtonKind.secondary,
                      expand: false,
                      onPressed: () => context.push(Routes.settleOf(p.id)),
                    )
                  : null,
            ),
        ],
    ];
  }

  List<Widget> _groups(List<Group> groups, List<BalanceBreakdown>? breakdown) {
    final l10n = AppLocalizations.of(context);
    if (groups.isEmpty) {
      return [
        const SizedBox(height: Space.s16),
        Text(
          l10n.splitsGroupsEmpty,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.text2),
        ),
      ];
    }
    return [
      ListSearch<Group>(
        items: groups,
        text: (g) => [
          g.name,
          l10n.splitsMembersCount(g.memberCount),
          if (breakdown != null) groupBalanceLabel(l10n, breakdown, g.id),
          for (final b in breakdown ?? const <BalanceBreakdown>[])
            for (final p in b.parts)
              if (p.groupId == g.id && p.netPaise != 0)
                '${b.name} ${plainRupees(p.netPaise)}',
        ].join(' '),
        builder: (context, shown) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _groupRows(shown, breakdown),
        ),
      ),
    ];
  }

  List<Widget> _groupRows(
    List<Group> groups,
    List<BalanceBreakdown>? breakdown,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return [
      for (final g in groups) ...[
        const SizedBox(height: Space.s16),
        OrbRow(
          key: ValueKey('overview-group-${g.id}'),
          flush: true,
          leading: GroupAvatar(
            groupId: g.id,
            photoFileId: g.photoFileId,
            size: SplitsTokens.rowOrb,
          ),
          title: g.name,
          subtitle: l10n.splitsMembersCount(g.memberCount),
          trailing: breakdown == null
              ? null
              : Text(
                  groupBalanceLabel(l10n, breakdown, g.id),
                  textAlign: TextAlign.end,
                ),
          onTap: () => context.push(Routes.groupOf(g.id)),
        ),
        for (final b in breakdown ?? const <BalanceBreakdown>[])
          for (final p in b.parts)
            if (p.groupId == g.id && p.netPaise != 0)
              OrbRow(
                key: ValueKey('overview-part-${g.id}-${b.userId}'),
                flush: true,
                leading: PersonOrb(
                  id: b.userId,
                  name: b.name,
                  size: SplitsTokens.chipOrb,
                ),
                title: p.netPaise > 0
                    ? l10n.splitsPersonOwesYou(
                        b.name.isEmpty ? l10n.splitsSomeone : b.name,
                      )
                    : l10n.splitsPersonYouOwe(
                        b.name.isEmpty ? l10n.splitsSomeone : b.name,
                      ),
                trailing: Text(
                  plainRupees(p.netPaise),
                  style: FincyType.amount.copyWith(color: colors.text),
                ),
                onTap: () =>
                    context.push(Routes.personOf(b.userId, groupId: g.id)),
              ),
      ],
    ];
  }
}

/// What you get back (positive) or owe (negative) in one group: the sum of
/// every person's part in it.
int groupNet(List<BalanceBreakdown> breakdown, String groupId) => openPaise(
  breakdown
      .expand((b) => b.parts)
      .where((p) => p.groupId == groupId)
      .fold(0, (sum, p) => sum + p.netPaise),
);

/// Your balance in a group, in words: the same on the tab, the overview and the
/// group's cover.
String groupBalanceLabel(
  AppLocalizations l10n,
  List<BalanceBreakdown> breakdown,
  String groupId,
) => balanceWords(
  l10n,
  groupNet(breakdown, groupId),
  cancelsOut: breakdown.any(
    (b) => b.parts.any((p) => p.groupId == groupId && p.netPaise != 0),
  ),
);

/// `You get back ₹440`, `You owe ₹350`, or what a zero means.
String balanceWords(
  AppLocalizations l10n,
  int net, {
  required bool cancelsOut,
}) => net > 0
    ? l10n.splitsYouGetBack(plainRupees(net))
    : net < 0
    ? l10n.splitsGroupYouOwe(plainRupees(net))
    : cancelsOut
    ? l10n.splitsBalancesCancelOut
    : l10n.splitsGroupSettled;

/// Where you stand: the net with you, what is coming in and going out, and the
/// month's lent line. Dashes until loaded (#95).
class _Total extends ConsumerWidget {
  const _Total({required this.data});

  final SplitsData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final pending = data.pending.requireValue;
    final summary = data.summary;
    // The combined total needs both parts. Without the server part the total
    // is the device part alone, with a note saying so.
    // The shared figure (the Home chip reads it too); a dash until it loads,
    // so the two screens never disagree.
    final owed = owedToYouTotal(summary, pending);
    final nets = [
      for (final b in data.balances.value ?? const <Balance>[]) b.netPaise,
      for (final m in pending.members) pending.net(m.id),
    ];
    final deviceOwe = [
      for (final m in pending.members) pending.net(m.id),
    ].where((n) => n < 0).fold<int>(0, (a, n) => a - n);
    final owe = summary == null
        ? nets.where((n) => n < 0).fold<int>(0, (a, n) => a - n)
        : summary.youOwe + deviceOwe;
    final lent = summary?.lentThisMonth;
    final net = owed == null ? null : openPaise(owed - owe);

    final String line;
    final String amount;
    if (net == null) {
      line = l10n.splitsNetWithYou;
      amount = '–';
    } else if (net == 0) {
      line = l10n.splitsNetWithYou;
      // Someone owes something, even when the net is zero.
      amount = nets.any((n) => n != 0) || owe != 0 || owed != 0
          ? l10n.splitsBalancesCancelOut
          : l10n.splitsSettledUp;
    } else {
      line = net > 0 ? l10n.splitsOverallGet : l10n.splitsOverallOwe;
      amount = plainRupees(net);
    }
    return AskingCard(
      key: const ValueKey('splits-total'),
      minHeight: 0,
      title: '$line $amount',
      figure: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(line, style: FincyType.askLine),
          const SizedBox(height: Space.s8),
          AskFigure(amount: amount),
        ],
      ),
      body: [
        l10n.splitsComingGoing(
          owed == null ? '–' : plainRupees(owed),
          owed == null ? '–' : plainRupees(owe),
        ),
        '${l10n.splitsLentThisMonth} ${lent == null ? '–' : plainRupees(lent)}',
      ].join('\n'),
    );
  }
}
