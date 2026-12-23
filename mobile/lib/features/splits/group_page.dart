import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/rings.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'group_avatar.dart';
import 'group_settings_sheet.dart';
import 'new_split_page.dart';
import 'pending_people.dart';
import 'settlement_detail_sheet.dart';
import 'person_grid.dart';
import 'split_detail_sheet.dart';
import 'split_drawer.dart';
import 'split_receipt.dart' show splitDay;
import 'history_merge.dart';
import 'split_snapshot.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'split_row_actions.dart';
import 'splits_widgets.dart';

/// How close to the end of the list (in pixels) the next page is read.
const double _pageAhead = 300;

/// One group: the net balance in rings of member orbs, the members with what
/// each owes, and the group's expenses.
class GroupPage extends ConsumerWidget {
  const GroupPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(groupDetailProvider(id));
    final me = ref.watch(meIdProvider);
    // The saved copy learns the members, so the popup has them the first time.
    ref.listen(groupDetailProvider(id), (_, next) {
      if (next.value case final d?) {
        unawaited(
          ref
              .read(splitSnapshotProvider.notifier)
              .rememberGroup(d.id, d.members),
        );
      }
    });

    final Widget body;
    if (detail.hasError || me.hasError) {
      body = groupErrorState(
        context,
        detail.error ?? me.error!,
        onRetry: () {
          ref
            ..invalidate(groupDetailProvider(id))
            ..invalidate(meIdProvider);
        },
      );
    } else if (!detail.hasValue || !me.hasValue) {
      body = LoadingState(message: l10n.splitsLoading);
    } else {
      body = _Content(
        group: detail.requireValue,
        me: me.requireValue,
        pending: ref.watch(pendingPeopleProvider).value ?? const PendingState(),
      );
    }

    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(
            title: detail.value?.name ?? l10n.splitsGroups,
            trailing: detail.hasValue
                ? IconButton(
                    tooltip: l10n.splitsGroupSettings,
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: () => showGroupSettings(context, id),
                  )
                : null,
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _Content extends ConsumerStatefulWidget {
  const _Content({
    required this.group,
    required this.me,
    required this.pending,
  });

  final GroupDetail group;
  final String me;
  final PendingState pending;

  @override
  ConsumerState<_Content> createState() => _ContentState();
}

class _ContentState extends ConsumerState<_Content> {
  /// Splits deleted from this list, gone before the next read lands.
  final _gone = <String>{};

  // Expenses read after the group's first page, and where the next page starts.
  final _more = <Expense>[];
  late String? _next = widget.group.nextBefore;
  bool _loading = false;
  bool _pageFailed = false;

  /// Bumped when the group is read again: a page still on its way for the old
  /// list is dropped when it arrives.
  int _generation = 0;

  // Settle-ups read after the first page, and where the next page starts.
  final _moreSettles = <Settlement>[];
  String? _settleNext;
  bool _settleNextKnown = false;

  GroupDetail get group => widget.group;
  String get me => widget.me;
  PendingState get pending => widget.pending;

  @override
  void didUpdateWidget(_Content old) {
    super.didUpdateWidget(old);
    // The group was read again (an edit, a delete): start from its first page.
    if (!identical(old.group, widget.group)) {
      _generation++;
      _loading = false;
      _more.clear();
      _next = widget.group.nextBefore;
      _pageFailed = false;
    }
  }

  List<Expense> _rawSplits() => [...group.expenses, ..._more];

  List<Settlement> _rawSettles() => [
    ...?ref.read(groupSettlementsProvider(group.id)).value?.items,
    ..._moreSettles,
  ];

  HistoryStamp? _splitsOldest() {
    final all = _rawSplits();
    return all.isEmpty
        ? null
        : (on: all.last.occurredOn, at: all.last.createdAt);
  }

  HistoryStamp? _settlesOldest() {
    final all = _rawSettles();
    return all.isEmpty
        ? null
        : (on: all.last.occurredOn, at: all.last.createdAt);
  }

  String? _settlesNext() => _settleNextKnown
      ? _settleNext
      : ref.read(groupSettlementsProvider(group.id)).value?.nextBefore;

  Future<void> _loadMore() async {
    final before = _next;
    final settleBefore = _settlesNext();
    if ((before == null && settleBefore == null) || _loading) return;
    // Read on from the stream that holds the history back (newest oldest).
    final fetch = historyFetch(
      splitsOldest: _splitsOldest(),
      splitsMore: before != null,
      settlesOldest: _settlesOldest(),
      settlesMore: settleBefore != null,
    );
    setState(() {
      _loading = true;
      _pageFailed = false;
    });
    final generation = _generation;
    final repo = ref.read(splitsRepositoryProvider);
    try {
      final page = before == null || !fetch.splits
          ? null
          : await repo.expenses(groupId: group.id, before: before);
      final settles = settleBefore == null || !fetch.settles
          ? null
          : await repo.settlements(groupId: group.id, before: settleBefore);
      if (!mounted || generation != _generation) return;
      setState(() {
        if (page != null) {
          _more.addAll(page.items);
          _next = page.nextBefore;
        }
        if (settles != null) {
          _moreSettles.addAll(settles.items);
          _settleNext = settles.nextBefore;
          _settleNextKnown = true;
        }
        _loading = false;
      });
    } on Object {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _pageFailed = true;
      });
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.extentAfter < _pageAhead && !_pageFailed) {
      unawaited(_loadMore());
    }
    return false;
  }

  String _signed(int net) => '${net > 0 ? '+' : '−'}${_money(net.abs())}';

  /// Paise only when there are some: a balance is never rounded away.
  String _money(int paise) =>
      formatRupees(Paise(paise), paise: paise % 100 != 0);

  /// The total, and under it what it means for the user: their share, or what
  /// the others owe them when they paid.
  Widget _expenseTrailing(AppLocalizations l10n, Expense e) {
    final mine = e.shares
        .where((x) => x.userId == me)
        .fold(0, (a, x) => a + x.paise);
    final others = e.shares
        .where((x) => x.userId != me)
        .fold(0, (a, x) => a + x.paise);
    final line = e.payerUserId == me
        ? (others > 0 ? l10n.splitsGroupLent(_money(others)) : null)
        : (mine > 0 ? l10n.splitsGroupBorrowed(_money(mine)) : null);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        AmountText(Paise(e.paise), paise: e.paise % 100 != 0),
        if (line != null)
          Text(
            line,
            style: Theme.of(
              context,
            ).textTheme.labelSmall!.copyWith(color: context.fincyColors.text2),
          ),
      ],
    );
  }

  /// People the user can settle with here: a balance that is not zero.
  List<({String id, String name, String? hue, int net})> _owing() => [
    for (final b in group.balances)
      if (b.userId != me && b.netPaise != 0)
        (id: b.userId, name: b.name, hue: b.orbHue, net: b.netPaise),
    for (final m in pending.inGroup(group.id))
      if (pending.net(m.id) != 0)
        (id: m.id, name: m.name, hue: null, net: pending.net(m.id)),
  ];

  /// Nothing to see in the sum, but money still owed between members.
  String _zeroCaption(AppLocalizations l10n) =>
      group.balances.any((b) => b.userId != me && b.netPaise != 0)
      ? l10n.splitsBalancesCancelOut
      : l10n.splitsSettledUp;

  String _settleRoute(String id) => id.startsWith(pendingIdPrefix)
      ? Routes.settleOf(id)
      : Routes.settleOf(id, groupId: group.id);

  /// One person owing: settle with them. Several: pick who first.
  Future<void> _settle() async {
    final owing = _owing();
    if (owing.length == 1) {
      await context.push(_settleRoute(owing.single.id));
      return;
    }
    final l10n = AppLocalizations.of(context);
    final id = await showFincyBottomSheet<String>(
      context,
      title: l10n.splitsGroupSettlePick,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final p in owing)
            OrbRow(
              key: ValueKey('settle-${p.id}'),
              leading: PersonOrb(
                id: p.id,
                hue: p.hue,
                size: SplitsTokens.rowOrb,
              ),
              // A deleted account has no name.
              title: p.name.isEmpty ? l10n.splitsSomeone : p.name,
              subtitle: balanceCaption(l10n, p.net),
              trailing: BalanceAmount(p.net),
              onTap: () => Navigator.of(sheet).pop(p.id),
            ),
        ],
      ),
    );
    if (id != null && mounted) await context.push(_settleRoute(id));
  }

  Widget _expenseRow(
    AppLocalizations l10n,
    Expense e,
    String Function(Expense e, String paid) addedBy,
    String Function(String userId) nameOf,
  ) {
    final colors = context.fincyColors;
    return SplitRowActions(
      key: ValueKey('split-row-${e.id}'),
      title: e.note ?? l10n.splitsExpenseFallback,
      paise: e.paise,
      onEdit: () => editSplitRow(context, ref, e),
      onDelete: () async {
        if (await deleteSplitRow(context, ref, e) && mounted) {
          setState(() => _gone.add(e.id));
        }
      },
      builder: (actions) => OrbRow(
        actions: actions,
        leading: FincyCard(
          radius: Radii.pill,
          child: SizedBox.square(
            dimension: SplitsTokens.rowOrb,
            child: Icon(
              Icons.receipt_long_outlined,
              size: Sizes.tileIcon,
              color: colors.text,
            ),
          ),
        ),
        title: e.note ?? l10n.splitsExpenseFallback,
        subtitle: addedBy(
          e,
          e.payerUserId == me
              ? l10n.splitsYouPaid(splitDay(e.occurredOn))
              : l10n.splitsPaidBy(
                  nameOf(e.payerUserId),
                  splitDay(e.occurredOn),
                ),
        ),
        trailing: _expenseTrailing(l10n, e),
        onTap: () => showSplitDetail(context, e.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    // Without people kept on this phone: their balance is not per group, so
    // it would count again in every group they are in.
    final net = group.net;
    final others = group.members.where((m) => m.userId != me).toList();
    final caption = net > 0
        ? l10n.splitsGetBack
        : net < 0
        ? l10n.splitsYouOwe
        : _zeroCaption(l10n);
    // Those who left are still named in the history.
    String nameOf(String userId) => [...group.members, ...group.formerMembers]
        .firstWhere(
          (m) => m.userId == userId,
          orElse: () => Member(userId: userId, name: ''),
        )
        .name;
    // An expense recorded by someone who is neither payer nor on a share.
    String addedBy(Expense e, String paid) {
      final outside =
          e.createdBy != e.payerUserId &&
          e.shares.every((x) => x.userId != e.createdBy);
      final name = nameOf(e.createdBy);
      if (!outside || name.isEmpty) return paid;
      return e.createdBy == me
          ? l10n.splitsPaidAddedByYou(paid)
          : l10n.splitsPaidAddedBy(paid, name);
    }

    int netOf(String userId) => group.balances
        .where((b) => b.userId == userId)
        .fold(0, (a, b) => a + b.netPaise);

    final expenses = [
      for (final e in [...group.expenses, ..._more])
        if (!e.deleted && !_gone.contains(e.id)) e,
    ];
    // The first page of settle-ups was read again (a delete, a new one).
    ref.listen(groupSettlementsProvider(group.id), (_, _) {
      _moreSettles.clear();
      _settleNextKnown = false;
    });
    final settles = [
      for (final x in [
        ...?ref.watch(groupSettlementsProvider(group.id)).value?.items,
        ..._moreSettles,
      ])
        if (!x.deleted) x,
    ];
    // A deleted account has no name. The user is never named in a settle-up:
    // only a party sees it as theirs, and then the row names the other side.
    String settleName(String userId) =>
        nameOf(userId).isEmpty ? l10n.splitsSomeone : nameOf(userId);
    // Splits and settle-ups together, newest day first.
    final history =
        <({DateTime on, DateTime at, Widget row})>[
          for (final e in expenses)
            (
              on: e.occurredOn,
              at: e.createdAt,
              row: _expenseRow(l10n, e, addedBy, settleName),
            ),
          for (final x in settles)
            (
              on: x.occurredOn,
              at: x.createdAt,
              row: SettlementRow(
                key: ValueKey('settle-row-${x.id}'),
                settlement: x,
                nameOf: settleName,
              ),
            ),
        ]..sort((a, b) {
          final c = b.on.compareTo(a.on);
          return c != 0 ? c : b.at.compareTo(a.at);
        });
    // Until both streams are read to the end, older items could be missing
    // between the loaded ones: hold those back.
    final cutoff = historyCutoff(
      splitsOldest: _splitsOldest(),
      splitsMore: _next != null,
      settlesOldest: _settlesOldest(),
      settlesMore: _settlesNext() != null,
    );
    if (cutoff != null) {
      history.removeWhere(
        (h) => compareStamps((on: h.on, at: h.at), cutoff) > 0,
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: PinnedBody(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The orb at the top of the rings sticks out above their box.
            const SizedBox(height: Space.s24),
            Center(
              child: Rings(
                size: SplitsTokens.groupRings,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: GroupAvatar(
                        groupId: group.id,
                        photoFileId: group.photoFileId,
                        size: SplitsTokens.centreOrb,
                      ),
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      caption,
                      style: text.bodyMedium!.copyWith(color: colors.text2),
                    ),
                    if (net != 0)
                      AmountText(
                        Paise(net.abs()),
                        paise: net % 100 != 0,
                        sign: net > 0 ? AmountSign.income : AmountSign.spend,
                        size: AmountSize.large,
                        alignment: Alignment.center,
                      ),
                  ],
                ),
                satellites: [
                  for (
                    var i = 0;
                    i < others.length && i < SplitsTokens.maxRingOrbs;
                    i++
                  )
                    RingSatellite(
                      angle: SplitsTokens.orbAngles[i],
                      child: PersonOrb(
                        id: others[i].userId,
                        hue: others[i].orbHue,
                        size: SplitsTokens.ringOrb,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Space.s24),
            SectionHeader(title: l10n.splitsMembers),
            const SizedBox(height: Space.s12),
            FincyCard(
              padding: FincyCard.inset,
              child: PersonGrid(
                children: [
                  // The user is a member too: listed first, as "You".
                  for (final m in group.members.where((m) => m.userId == me))
                    PersonGridTile(
                      id: m.userId,
                      name: l10n.profileGroupYou,
                      hue: m.orbHue,
                    ),
                  for (final m in others)
                    PersonGridTile(
                      id: m.userId,
                      name: m.name,
                      hue: m.orbHue,
                      note: netOf(m.userId) == 0
                          ? l10n.splitsSettledUp
                          : _signed(netOf(m.userId)),
                      onTap: () => context.push(
                        Routes.personOf(m.userId, groupId: group.id),
                      ),
                    ),
                  for (final m in pending.inGroup(group.id))
                    PersonGridTile(
                      id: m.id,
                      name: m.name,
                      note: pending.net(m.id) == 0
                          ? l10n.splitsNotOnFincy
                          : _signed(pending.net(m.id)),
                      dimmed: true,
                      dashed: true,
                      onTap: () => context.push(Routes.personOf(m.id)),
                    ),
                  for (final p in group.pendingInvites)
                    PersonGridTile(
                      key: ValueKey('invited-${p.userId}'),
                      id: p.userId,
                      name: p.name,
                      hue: p.orbHue,
                      note: l10n.addPersonInvitedWaiting,
                      dimmed: true,
                      dashed: true,
                    ),
                ],
              ),
            ),
            const SizedBox(height: Space.s24),
            SectionHeader(title: l10n.splitsExpenses),
            const SizedBox(height: Space.s12),
            FincyCard(
              child: history.isEmpty
                  ? Padding(
                      padding: FincyCard.inset,
                      child: Text(
                        l10n.splitsNoExpenses,
                        style: text.bodyMedium!.copyWith(color: colors.text3),
                      ),
                    )
                  : Column(
                      children: separated([for (final h in history) h.row]),
                    ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: Space.s16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_pageFailed)
              Padding(
                padding: const EdgeInsets.only(top: Space.s8),
                child: TextButton(
                  onPressed: _loadMore,
                  child: Text(l10n.splitsErrorRetry),
                ),
              ),
          ],
        ),
        actions: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            FincyButton(
              kind: FincyButtonKind.outline,
              label: l10n.splitsGroupSplit,
              onPressed: () =>
                  showSplitDrawer(context, SplitNewArgs(groupId: group.id)),
            ),
            const SizedBox(height: Space.s12),
            FincyButton(
              key: const ValueKey('group-settle'),
              kind: FincyButtonKind.secondary,
              label: l10n.splitsSettleUp,
              onPressed: _owing().isEmpty ? null : _settle,
            ),
          ],
        ),
      ),
    );
  }
}
