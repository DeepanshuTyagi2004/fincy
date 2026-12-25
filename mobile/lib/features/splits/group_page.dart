import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/day_heading.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_search.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/fincy_date_picker.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/search_field.dart';
import '../../widgets/states.dart';
import 'group_avatar.dart';
import 'group_filters.dart';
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
import 'splits_overview.dart' show balanceWords;
import 'splits_repository.dart';
import 'split_row_actions.dart';
import 'splits_widgets.dart';

/// How close to the end of the list (in pixels) the next page is read.
const double _pageAhead = 300;

/// The cover's least height.
const double _coverHeight = 236;

/// One group under its cover: settle up and balances, then its splits and
/// settle-ups day by day, with search and filters.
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
          Morph(
            child: KeyedSubtree(
              key: ValueKey(detail.hasValue),
              child: SplitsHeader(
                // The cover carries the name once the group is there.
                title: detail.hasValue ? '' : l10n.splitsGroups,
                trailing: detail.hasValue
                    ? FincyIconButton(
                        icon: Icons.settings_outlined,
                        label: l10n.splitsGroupSettings,
                        onPressed: () => showGroupSettings(context, id),
                      )
                    : null,
              ),
            ),
          ),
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

  var _filter = const GroupFilter();
  final _search = TextEditingController();

  /// Which filter's choices are open: `who`, `when` or none.
  String? _menu;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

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
  String _money(int paise) => formatRupees(Paise(paise));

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
        AmountText(Paise(e.paise)),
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
                name: p.name,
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
        flush: true,
        leading: const FincyAppTile.icon(Icons.receipt_long_outlined),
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
    final today = istDay(ref.watch(nowProvider));
    // Without people kept on this phone: their balance is not per group, so
    // it would count again in every group they are in.
    final net = group.net;
    final others = group.members.where((m) => m.userId != me).toList();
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

    final expenses = [
      for (final e in [...group.expenses, ..._more])
        if (!e.deleted && !_gone.contains(e.id)) e,
    ];
    // The first page of settle-ups was read again (a delete, a new one).
    ref.listen(groupSettlementsProvider(group.id), (_, _) {
      _moreSettles.clear();
      _settleNextKnown = false;
    });
    final firstSettles = ref.watch(groupSettlementsProvider(group.id));
    final settles = [
      for (final x in [...?firstSettles.value?.items, ..._moreSettles])
        if (!x.deleted) x,
    ];
    // A deleted account has no name. The user is never named in a settle-up:
    // only a party sees it as theirs, and then the row names the other side.
    String settleName(String userId) =>
        nameOf(userId).isEmpty ? l10n.splitsSomeone : nameOf(userId);
    final openWith = {
      for (final b in group.balances)
        if (b.userId != me && b.netPaise != 0) b.userId,
    };
    final filter = _filter;
    // Splits and settle-ups together, newest day first. `paise` is a split's
    // total (a settle-up counts for nothing in the day's figure).
    final history =
        <({DateTime on, DateTime at, int paise, Widget row})>[
          for (final e in expenses)
            if (filter.matchesSplit(
              e,
              me: me,
              today: today,
              title: e.note ?? l10n.splitsExpenseFallback,
              payerName: e.payerUserId == me
                  ? l10n.splitsYou
                  : settleName(e.payerUserId),
              openWith: openWith,
            ))
              (
                on: e.occurredOn,
                at: e.createdAt,
                paise: e.paise,
                row: _expenseRow(l10n, e, addedBy, settleName),
              ),
          for (final x in settles)
            if (filter.matchesSettlement(
              x,
              today: today,
              names:
                  '${x.fromUserId == me ? l10n.splitsYou : settleName(x.fromUserId)} '
                  '${x.toUserId == me ? l10n.splitsYou : settleName(x.toUserId)}',
            ))
              (
                on: x.occurredOn,
                at: x.createdAt,
                paise: 0,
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
    final more = _next != null || _settlesNext() != null;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: PinnedBody(
        bodySide: PinnedBody.cardSide,
        body: CardLed(
          card: _cover(context, net, others),
          children: [
            const SizedBox(height: Space.s12),
            _pair(
              context,
              FincyButton(
                key: const ValueKey('group-settle'),
                kind: FincyButtonKind.secondary,
                label: l10n.splitsSettleUp,
                onPressed: _owing().isEmpty ? null : _settle,
              ),
              FincyButton(
                key: const ValueKey('group-balances'),
                kind: FincyButtonKind.secondary,
                label: l10n.splitsBalancesButton,
                onPressed: () => _showBalances(others),
              ),
            ),
            const SizedBox(height: Space.s12),
            FincySearchField(
              hint: l10n.splitsSearchHint,
              fieldKey: const ValueKey('group-search'),
              controller: _search,
              onChanged: (q) =>
                  setState(() => _filter = _filter.copy(query: q)),
            ),
            const SizedBox(height: Space.s12),
            ..._filterBar(context, today, settleName),
            Reveal(
              child: !(history.isEmpty && !filter.active)
                  ? null
                  : Padding(
                      padding: const EdgeInsets.symmetric(vertical: Space.s24),
                      child: Text(
                        l10n.splitsNoExpenses,
                        style: text.bodyMedium!.copyWith(color: colors.text3),
                      ),
                    ),
            ),
            Reveal(
              child: history.isEmpty && filter.active
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _noMatches(context, openWith.isEmpty),
                    )
                  : null,
            ),
            ..._days(context, history, today, cutoff),
            Reveal(
              child: firstSettles.hasError && !firstSettles.hasValue
                  ? HistoryFailed(
                      retryKey: const ValueKey('group-history-retry'),
                      onRetry: () =>
                          ref.invalidate(groupSettlementsProvider(group.id)),
                    )
                  : null,
            ),
            Reveal(
              child: !_loading
                  ? null
                  : const Padding(
                      padding: EdgeInsets.only(top: Space.s16),
                      child: Center(child: CircularProgressIndicator()),
                    ),
            ),
            Reveal(
              child: !_pageFailed
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(top: Space.s8),
                      child: TextButton(
                        onPressed: _loadMore,
                        child: Text(l10n.splitsErrorRetry),
                      ),
                    ),
            ),
            Reveal(
              child: !_pageFailed && filter.active && more && !_loading
                  ? TextButton(
                      key: const ValueKey('group-search-older'),
                      onPressed: _loadMore,
                      child: Text(l10n.splitsSearchOlder),
                    )
                  : null,
            ),
          ],
        ),
        actions: FincyButton(
          label: l10n.splitsGroupSplit,
          onPressed: () =>
              showSplitDrawer(context, SplitNewArgs(groupId: group.id)),
        ),
      ),
    );
  }

  Widget _pair(BuildContext context, Widget first, Widget second) =>
      stackButtons(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            first,
            const SizedBox(height: Space.s8),
            second,
          ],
        )
      : Row(
          children: [
            Expanded(child: first),
            const SizedBox(width: Space.s8),
            Expanded(child: second),
          ],
        );

  /// The photo or silk with the members' faces, the name and where you stand.
  Widget _cover(BuildContext context, int net, List<Member> others) {
    final l10n = AppLocalizations.of(context);
    final words =
        net == 0 &&
            !group.balances.any((b) => b.userId != me && b.netPaise != 0)
        ? l10n.splitsEveryoneSettled
        : balanceWords(l10n, net, cancelsOut: true);
    return GroupCover(
      art: GroupArt(groupId: group.id, photoFileId: group.photoFileId),
      height: _coverHeight,
      child: Padding(
        padding: const EdgeInsets.all(Space.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: Space.s48),
            CoverFaces(
              names: [
                for (final m in others.take(SplitsTokens.maxRingOrbs)) m.name,
              ],
            ),
            const SizedBox(height: Space.s12),
            Semantics(
              header: true,
              child: Text(
                group.name,
                maxLines: SplitsTokens.nameLines,
                overflow: TextOverflow.ellipsis,
                style: FincyType.say34,
              ),
            ),
            const SizedBox(height: Space.s4),
            Text(words, style: FincyType.body),
          ],
        ),
      ),
    );
  }

  List<Widget> _filterBar(
    BuildContext context,
    DateTime today,
    String Function(String userId) nameOf,
  ) {
    final l10n = AppLocalizations.of(context);
    final filter = _filter;
    String call(String id) => id == me ? l10n.splitsYou : nameOf(id);
    String dateLabel() => switch (filter.when) {
      GroupWhen.any => l10n.splitsDateChip,
      GroupWhen.week => l10n.dateLast7,
      GroupWhen.today => l10n.splitsDayToday,
      GroupWhen.range => l10n.dateSpan(
        splitDay(filter.range!.start),
        splitDay(filter.range!.end),
      ),
    };
    void set(GroupFilter next) => setState(() {
      _filter = next;
      _menu = null;
    });
    Widget toggle(String menu, String label, bool selected) => FincyChip(
      key: ValueKey('group-filter-$menu'),
      label: label,
      selected: selected,
      icon: _menu == menu
          ? Icons.keyboard_arrow_up_rounded
          : Icons.keyboard_arrow_down_rounded,
      onTap: () => setState(() => _menu = _menu == menu ? null : menu),
    );
    Widget choice(String label, bool on, VoidCallback onTap) =>
        FincyChip(label: label, selected: on, single: true, onTap: onTap);
    final payers = [
      me,
      for (final m in [...group.members, ...group.formerMembers])
        if (m.userId != me) m.userId,
    ];
    final choices = switch (_menu) {
      'who' => [
        choice(
          l10n.splitsAnyone,
          filter.payerId == null,
          () => set(filter.copy(payerId: () => null)),
        ),
        for (final id in payers)
          choice(
            call(id),
            filter.payerId == id,
            () => set(filter.copy(payerId: () => id)),
          ),
      ],
      'when' => [
        for (final (w, label) in [
          (GroupWhen.any, l10n.splitsAnyDate),
          (GroupWhen.week, l10n.dateLast7),
          (GroupWhen.today, l10n.splitsDayToday),
        ])
          choice(label, filter.when == w, () => set(filter.copy(when: w))),
        choice(l10n.splitsPickDates, filter.when == GroupWhen.range, () async {
          final picked = await showFincyDateRangePicker(
            context,
            today: today,
            initial: filter.range,
          );
          if (picked == null || !mounted) return;
          set(_filter.copy(when: GroupWhen.range, range: picked));
        }),
      ],
      _ => const <Widget>[],
    };
    return [
      MorphSize(
        child: Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            toggle(
              'who',
              filter.payerId == null
                  ? l10n.splitsWhoPaid
                  : l10n.splitsWhoPaidNamed(call(filter.payerId!)),
              filter.payerId != null,
            ),
            toggle('when', dateLabel(), filter.when != GroupWhen.any),
            FincyChip(
              key: const ValueKey('group-filter-unsettled'),
              label: l10n.splitsUnsettled,
              selected: filter.unsettled,
              onTap: () => set(filter.copy(unsettled: !filter.unsettled)),
            ),
            if (filter.active)
              FincyChip(
                key: const ValueKey('group-filter-clear'),
                label: l10n.splitsClearFilters,
                icon: Icons.close_rounded,
                onTap: _clear,
              ),
          ],
        ),
      ),
      Reveal(
        child: choices.isEmpty
            ? null
            : Morph(
                child: KeyedSubtree(
                  key: ValueKey(_menu),
                  child: Padding(
                    padding: const EdgeInsets.only(top: Space.s8),
                    child: Wrap(
                      spacing: Space.s8,
                      runSpacing: Space.s8,
                      children: choices,
                    ),
                  ),
                ),
              ),
      ),
    ];
  }

  void _clear() => setState(() {
    _filter = const GroupFilter();
    _menu = null;
    _search.clear();
  });

  List<Widget> _noMatches(BuildContext context, bool allSettled) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return [
      const SizedBox(height: Space.s24),
      Text(
        l10n.splitsNoMatches,
        textAlign: TextAlign.center,
        style: FincyType.say26.copyWith(color: colors.text),
      ),
      const SizedBox(height: Space.s8),
      Text(
        _filter.unsettled && allSettled
            ? l10n.splitsNothingUnsettled
            : l10n.splitsNoMatchesBody,
        textAlign: TextAlign.center,
        style: FincyType.p.copyWith(color: colors.text2),
      ),
    ];
  }

  /// The history under a heading per day. A day's figure is its splits' total,
  /// shown only when no older one of that day can still be unread.
  List<Widget> _days(
    BuildContext context,
    List<({DateTime on, DateTime at, int paise, Widget row})> history,
    DateTime today,
    HistoryStamp? cutoff,
  ) {
    final out = <Widget>[];
    for (var i = 0; i < history.length;) {
      final day = history[i].on;
      var total = 0;
      var j = i;
      for (; j < history.length && history[j].on == day; j++) {
        total += history[j].paise;
      }
      final complete = cutoff == null || day.isAfter(cutoff.on);
      out
        ..add(const SizedBox(height: Space.s16))
        ..add(
          DayHeading(
            day: day,
            now: DateTime.utc(today.year, today.month, today.day),
            total: complete && total > 0 ? _money(total) : null,
          ),
        )
        ..addAll([for (; i < j; i++) history[i].row]);
    }
    return out;
  }

  /// Every member with what is owed, and those not in yet.
  Future<void> _showBalances(List<Member> others) {
    final l10n = AppLocalizations.of(context);
    int netOf(String userId) => group.balances
        .where((b) => b.userId == userId)
        .fold(0, (a, b) => a + b.netPaise);
    void open(BuildContext sheet, String route) {
      Navigator.of(sheet).pop();
      context.push(route);
    }

    String owed(int net, String otherwise) =>
        net == 0 ? otherwise : _signed(net);
    // Left the group or deleted the account, but still in the totals.
    final gone = [
      for (final b in group.balances)
        if (b.netPaise != 0 && !group.members.any((m) => m.userId == b.userId))
          b,
    ];
    final goneIds = {for (final b in gone) b.userId};
    return showFincyBottomSheet<void>(
      context,
      title: l10n.splitsBalancesButton,
      builder: (sheet) {
        ({String text, Widget tile}) tile(
          String id,
          String name, {
          Key? key,
          String? note,
          bool away = false,
          VoidCallback? onTap,
        }) => (
          text: '$name ${note ?? ''}',
          tile: PersonGridTile(
            key: key,
            id: id,
            name: name,
            note: note,
            dimmed: away,
            dashed: away,
            onTap: onTap,
          ),
        );
        final tiles = [
          // The user is a member too: listed first, as "You".
          for (final m in group.members.where((m) => m.userId == me))
            tile(m.userId, l10n.profileGroupYou),
          for (final m in others)
            tile(
              m.userId,
              m.name,
              note: owed(netOf(m.userId), l10n.splitsSettledUp),
              onTap: () =>
                  open(sheet, Routes.personOf(m.userId, groupId: group.id)),
            ),
          for (final b in gone)
            tile(
              b.userId,
              b.name.isEmpty ? l10n.splitsSomeone : b.name,
              note: _signed(b.netPaise),
              away: true,
              onTap: () =>
                  open(sheet, Routes.personOf(b.userId, groupId: group.id)),
            ),
          for (final m in pending.inGroup(group.id))
            tile(
              m.id,
              m.name,
              note: owed(pending.net(m.id), l10n.splitsNotOnFincy),
              away: true,
              onTap: () => open(sheet, Routes.personOf(m.id)),
            ),
          // Invited back while something is open: listed above with it.
          for (final p in group.pendingInvites)
            if (!goneIds.contains(p.userId))
              tile(
                p.userId,
                p.name,
                key: ValueKey('invited-${p.userId}'),
                note: l10n.addPersonInvitedWaiting,
                away: true,
              ),
        ];
        return ListSearch<({String text, Widget tile})>(
          items: tiles,
          text: (t) => t.text,
          builder: (context, shown) =>
              PersonGrid(children: [for (final t in shown) t.tile]),
        );
      },
    );
  }
}
