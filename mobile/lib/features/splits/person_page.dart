import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/list_row.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_search.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'balance_rows.dart';
import 'invite_to_fincy_sheet.dart';
import 'people_repository.dart';
import 'pending_people.dart';
import 'remove_pending_person.dart';
import 'history_merge.dart';
import 'person_view.dart';
import 'settlement_detail_sheet.dart';
import 'share_text.dart';
import 'split_receipt.dart' show splitDay;
import 'split_drawer.dart';
import 'split_form.dart' show SplitNewArgs;
import 'split_detail_sheet.dart';
import 'split_row_actions.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// One person: what is owed between them and the user, and a way to settle.
/// [groupId] is set when opened from a group, so settling nets in the group.
class PersonPage extends ConsumerWidget {
  const PersonPage({super.key, required this.id, this.groupId});

  final String id;
  final String? groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final key = (id: id, groupId: groupId);
    final person = ref.watch(personViewProvider(key));
    // A refresh shows loading, not the old net: a stale amount must not be
    // shown or prefilled into the settle form.
    final Widget body = person.when(
      skipLoadingOnRefresh: false,
      loading: () => LoadingState(message: l10n.splitsLoading),
      error: (e, _) => networkErrorStateFor(
        e,
        onRetry: () {
          ref
            ..invalidate(balancesProvider)
            ..invalidate(balanceBreakdownProvider)
            ..invalidate(pendingPeopleProvider)
            ..invalidate(groupDetailProvider)
            ..invalidate(peopleProvider)
            ..invalidate(personSplitsProvider)
            ..invalidate(personSettlementsProvider)
            ..invalidate(personViewProvider(key));
        },
        fallbackTitle: l10n.splitsErrorTitle,
        fallbackMessage: l10n.splitsErrorMessage,
      ),
      data: (view) => view == null
          ? EmptyState(
              icon: Icons.check_circle_outline,
              title: l10n.splitsNotFoundTitle,
              message: l10n.splitsNotFoundMessage,
            )
          : _Content(person: view.named(l10n.splitsSomeone), groupId: groupId),
    );

    final shown = person.value?.named(l10n.splitsSomeone);
    return FincyScaffold(
      body: Column(
        children: [
          Morph(
            child: KeyedSubtree(
              key: ValueKey(shown == null || person.isLoading),
              child: SplitsHeader(
                // The card carries the name once the person is there.
                title: shown == null || person.isLoading
                    ? l10n.splitsBalanceTitle
                    : '',
                trailing: shown == null || person.isLoading
                    ? null
                    : FincyIconButton(
                        key: const ValueKey('person-more'),
                        icon: Icons.more_horiz_rounded,
                        label: l10n.splitsMoreLabel,
                        onPressed: () => _more(context, ref, shown),
                      ),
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

  /// A new bill, and for someone kept only on this phone, removing them.
  Future<void> _more(BuildContext context, WidgetRef ref, PersonView person) {
    final l10n = AppLocalizations.of(context);
    return showFincyBottomSheet<void>(
      context,
      title: l10n.splitsMoreTitle,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListRow(
            key: const ValueKey('person-split'),
            icon: Icons.call_split_rounded,
            title: l10n.splitsEmptyAction,
            onTap: () {
              Navigator.of(sheet).pop();
              showSplitDrawer(context, SplitNewArgs(groupId: groupId));
            },
          ),
          // Nothing to record or share when nothing is owed.
          if (person.net != 0 || person.cancelsOut)
            ListRow(
              key: const ValueKey('person-record'),
              icon: Icons.account_balance_wallet_outlined,
              title: l10n.splitsRecordPayment,
              onTap: () {
                Navigator.of(sheet).pop();
                context.push(Routes.settleOf(person.id, groupId: groupId));
              },
            ),
          if (person.net != 0)
            ListRow(
              key: const ValueKey('person-share'),
              icon: Icons.ios_share,
              title: l10n.splitsShareBalance,
              onTap: () {
                Navigator.of(sheet).pop();
                final amount = plainRupees(person.net);
                ref.read(inviteSharerProvider)(
                  person.net > 0
                      ? l10n.splitsShareOwesMe(person.name, amount)
                      : l10n.splitsShareIOwe(person.name, amount),
                );
              },
            ),
          // Someone kept only on this phone can be removed with their
          // entries (#191).
          if (person.pending)
            ListRow(
              key: const ValueKey('person-remove'),
              icon: Icons.delete_outline_rounded,
              iconColor: context.fincyColors.error,
              title: l10n.splitsRemovePerson(person.name),
              onTap: () async {
                Navigator.of(sheet).pop();
                final removed = await removePendingPerson(
                  context,
                  ref,
                  id: person.id,
                  name: person.name,
                );
                if (removed && context.mounted) leave(context);
              },
            ),
        ],
      ),
    );
  }
}

class _Content extends ConsumerStatefulWidget {
  const _Content({required this.person, required this.groupId});

  final PersonView person;
  final String? groupId;

  @override
  ConsumerState<_Content> createState() => _ContentState();
}

class _ContentState extends ConsumerState<_Content> {
  PersonView get person => widget.person;
  String? get groupId => widget.groupId;

  /// Splits deleted from this list, gone before the next read lands.
  final _gone = <String>{};

  PersonSplitsKey get _key => (userId: person.id, groupId: groupId);

  // Splits read after the first page, and where the next page starts.
  final _more = <Expense>[];
  String? _next;
  bool _nextKnown = false;

  // Settle-ups read after the first page, and where the next page starts.
  final _moreSettles = <Settlement>[];
  String? _settleNext;
  bool _settleNextKnown = false;
  bool _loading = false;
  bool _pageFailed = false;

  /// Bumped when the first page is read again: a page still on its way for
  /// the old list is dropped when it arrives.
  int _generation = 0;

  List<Expense> _rawSplits(ExpensePage? first) => [...?first?.items, ..._more];

  List<Settlement> _rawSettles() => [
    ...?ref.read(personSettlementsProvider(_key)).value?.items,
    ..._moreSettles,
  ];

  HistoryStamp? _splitsOldest(ExpensePage? first) {
    final all = _rawSplits(first);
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

  String? _splitsNext(ExpensePage? first) =>
      _nextKnown ? _next : first?.nextBefore;

  String? _settlesNext() => _settleNextKnown
      ? _settleNext
      : ref.read(personSettlementsProvider(_key)).value?.nextBefore;

  Future<void> _loadMore(ExpensePage first) async {
    final before = _splitsNext(first);
    final settleBefore = _settlesNext();
    if ((before == null && settleBefore == null) || _loading) return;
    // Read on from the stream that holds the history back (newest oldest).
    final fetch = historyFetch(
      splitsOldest: _splitsOldest(first),
      splitsMore: before != null,
      settlesOldest: _settlesOldest(),
      settlesMore: settleBefore != null,
    );
    final generation = _generation;
    setState(() {
      _loading = true;
      _pageFailed = false;
    });
    final repo = ref.read(splitsRepositoryProvider);
    try {
      final page = before == null || !fetch.splits
          ? null
          : await repo.expenses(
              withUserId: person.id,
              groupId: groupId,
              before: before,
            );
      final settles = settleBefore == null || !fetch.settles
          ? null
          : await repo.settlements(
              withUserId: person.id,
              groupId: groupId,
              before: settleBefore,
            );
      if (!mounted || generation != _generation) return;
      setState(() {
        if (page != null) {
          _more.addAll(page.items);
          _next = page.nextBefore;
          _nextKnown = true;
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

  @override
  Widget build(BuildContext context) {
    final first = person.pending
        ? null
        : ref.watch(personSplitsProvider(_key)).value;
    // The first page was read again (an edit, a delete): start over.
    ref.listen(personSplitsProvider(_key), (_, _) {
      _generation++;
      _more.clear();
      _nextKnown = false;
      _pageFailed = false;
      _loading = false;
    });
    // The first page of settle-ups was read again (a delete, a new one).
    if (!person.pending) {
      ref.listen(personSettlementsProvider(_key), (_, _) {
        _generation++;
        _moreSettles.clear();
        _settleNextKnown = false;
        _loading = false;
      });
    }
    final l10n = AppLocalizations.of(context);
    final net = person.net;
    // What the big figure means.
    final line = net > 0
        ? l10n.splitsPersonOwesYou(person.name)
        : net < 0
        ? l10n.splitsPersonYouOwe(person.name)
        : person.cancelsOut
        ? l10n.splitsCancelOut(person.name)
        : groupId != null && !person.pending
        ? l10n.splitsSettledInGroup(person.name)
        : l10n.splitsSettledWith(person.name);

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        // Depth 0 only: the search field scrolls its own text.
        if (n.depth == 0 &&
            first != null &&
            n.metrics.extentAfter < 300 &&
            !_pageFailed) {
          unawaited(_loadMore(first));
        }
        return false;
      },
      child: ScrollEdgeFade(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            Space.screen,
            Space.s8,
            Space.screen,
            FincyContentInset.of(context) + Space.s24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [_card(context, line), ..._history(context, first)],
          ),
        ),
      ),
    );
  }

  /// Who, where you stand with them, and what to do about it.
  Widget _card(BuildContext context, String line) {
    final l10n = AppLocalizations.of(context);
    final net = person.net;
    final amount = net == 0 ? l10n.splitsSettledUp : plainRupees(net);
    return AskingCard(
      minHeight: 0,
      header: Row(
        children: [
          OnAskCard(
            child: PersonOrb(
              id: person.id,
              name: person.name,
              size: SplitsTokens.gridOrb,
            ),
          ),
          const SizedBox(width: Space.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(person.name, style: FincyType.heading),
                ),
                if (person.pending)
                  Text(
                    l10n.splitsPendingPhone(person.phone!),
                    style: FincyType.s,
                  ),
              ],
            ),
          ),
        ],
      ),
      title: '$line $amount',
      figure: AskFigure(line: line, amount: amount),
      actions: [
        // Nothing to settle when nothing is owed in any group.
        if (net != 0 || person.cancelsOut)
          AskingButton(
            label: l10n.splitsSettleUp,
            filled: true,
            onPressed: () =>
                context.push(Routes.settleOf(person.id, groupId: groupId)),
          ),
        // Someone not on Fincy yet can be invited from here.
        if (person.pending)
          AskingButton(
            key: const ValueKey('person-invite'),
            label: l10n.inviteToFincyTitle,
            onPressed: () => showInviteToFincy(
              context,
              name: person.name,
              phone: person.phone!,
              id: person.id,
            ),
          ),
      ],
    );
  }

  /// The entries kept on this phone.
  List<_Line> _localLines() {
    final l10n = AppLocalizations.of(context);
    return [
      for (final e in person.history)
        () {
          final title = e.settlement
              ? l10n.settleDetailTitle
              : e.note ?? l10n.splitsExpenseFallback;
          return (
            text: '$title ${formatIstDate(e.at)} ${signedRupees(e.paise)}',
            local: true,
            on: e.at,
            at: e.at,
            row: _Moment(
              paidBack: e.settlement,
              child: SplitRowActions(
                key: ValueKey('local-entry-${e.at.microsecondsSinceEpoch}'),
                local: true,
                title: title,
                paise: e.paise,
                onDelete: () => deleteLocalEntry(ref, e),
                builder: (actions) => OrbRow(
                  actions: actions,
                  flush: true,
                  title: title,
                  subtitle: formatIstDate(e.at),
                  trailing: BalanceAmount(e.paise),
                ),
              ),
            ),
          );
        }(),
    ];
  }

  /// The history under its headings, with one search over all that is loaded.
  List<Widget> _history(BuildContext context, ExpensePage? first) {
    final l10n = AppLocalizations.of(context);
    final local = _localLines();
    final server = person.pending ? null : _serverHistory(context, first);
    final lines = [...local, ...?server?.lines];
    return [
      if (lines.length >= ListSearch.defaultMinimum)
        const SizedBox(height: Space.s16),
      ListSearch<_Line>(
        key: const ValueKey('person-search'),
        items: lines,
        text: (line) => line.text,
        builder: (context, shown) {
          // A search looks through everything loaded, held back or not.
          final searching = !identical(shown, lines);
          final mine = [
            for (final line in shown)
              if (line.local) line.row,
          ];
          final cutoff = server?.cutoff;
          final shared = [
            for (final line in shown)
              if (!line.local &&
                  (searching ||
                      cutoff == null ||
                      compareStamps((on: line.on, at: line.at), cutoff) <= 0))
                line.row,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (mine.isNotEmpty) ...[
                const SizedBox(height: Space.s24),
                SectionHeader(title: l10n.splitsHistory),
                const SizedBox(height: Space.s12),
                ...mine,
              ],
              if (server != null &&
                  server.any &&
                  (!searching || shared.isNotEmpty)) ...[
                const SizedBox(height: Space.s24),
                SectionHeader(title: l10n.splitsWithName(person.name)),
                const SizedBox(height: Space.s12),
                ...shared,
              ],
            ],
          );
        },
      ),
      ...?server?.after,
    ];
  }

  /// The server's splits and settle-ups, newest day first, and what goes under
  /// them: the next page's progress and errors.
  ({List<_Line> lines, bool any, HistoryStamp? cutoff, List<Widget> after})
  _serverHistory(BuildContext context, ExpensePage? first) {
    final l10n = AppLocalizations.of(context);
    final splits = [
      for (final e in [...?first?.items, ..._more])
        if (!e.deleted && !_gone.contains(e.id)) e,
    ];
    final settles = [
      for (final x in [
        ...?ref.watch(personSettlementsProvider(_key)).value?.items,
        ..._moreSettles,
      ])
        if (!x.deleted) x,
    ];
    // A failed read is not an empty history.
    final failed =
        ref.watch(personSplitsProvider(_key)).hasError ||
        ref.watch(personSettlementsProvider(_key)).hasError;
    // One shape, whatever the history holds, so each line grows and closes.
    final after = <Widget>[
      Reveal(
        child: _loading
            ? const Padding(
                padding: EdgeInsets.only(top: Space.s16),
                child: Center(child: CircularProgressIndicator()),
              )
            : null,
      ),
      Reveal(
        child: _pageFailed && first != null
            ? Padding(
                padding: const EdgeInsets.only(top: Space.s8),
                child: TextButton(
                  onPressed: () => _loadMore(first),
                  child: Text(l10n.splitsErrorRetry),
                ),
              )
            : null,
      ),
      Reveal(
        child: !failed
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: Space.s16),
                  Text(l10n.splitsHistoryFailed, textAlign: TextAlign.center),
                  TextButton(
                    key: const ValueKey('person-history-retry'),
                    onPressed: () => ref
                      ..invalidate(personSplitsProvider(_key))
                      ..invalidate(personSettlementsProvider(_key)),
                    child: Text(l10n.splitsErrorRetry),
                  ),
                ],
              ),
      ),
    ];
    if (splits.isEmpty && settles.isEmpty && !_loading) {
      return (lines: const [], any: false, cutoff: null, after: after);
    }
    final me = ref.watch(meIdProvider).value;
    // Only the other party is ever named: the user's own side reads "You".
    String settleName(String id) =>
        id == person.id ? person.name : l10n.splitsYou;
    final groupNames = {
      for (final g in ref.watch(groupsProvider).value ?? const <Group>[])
        g.id: g.name,
    };
    // What this split did between the two of them: the person's share when the
    // user paid, minus the user's share when the person paid; null when a third
    // party paid.
    int? netOf(Expense e) {
      int shareOf(String id) =>
          e.shares.where((x) => x.userId == id).fold(0, (a, x) => a + x.paise);
      if (e.payerUserId == me) return shareOf(person.id);
      if (e.payerUserId == person.id && me != null) return -shareOf(me);
      return null;
    }

    String tagOf(Expense e) =>
        e.groupId == null ? l10n.splitsJustYouTwo : groupNames[e.groupId] ?? '';
    // Until both streams are read to the end, older items could be missing
    // between the loaded ones: hold those back.
    final cutoff = historyCutoff(
      splitsOldest: _splitsOldest(first),
      splitsMore: _splitsNext(first) != null,
      settlesOldest: _settlesOldest(),
      settlesMore: _settlesNext() != null,
    );
    String textOf(Expense e) {
      final net = netOf(e);
      return [
        e.note ?? l10n.splitsExpenseFallback,
        formatIstDate(
          istDayStartUtc(
            e.occurredOn.year,
            e.occurredOn.month,
            e.occurredOn.day,
          ),
        ),
        tagOf(e),
        plainRupees(e.paise),
        if (net != null && net != 0) ...[
          plainRupees(net),
          net > 0 ? l10n.splitsRowLent : l10n.splitsRowBorrowed,
        ],
      ].join(' ');
    }

    // Splits and settle-ups together, newest day first.
    final history =
        <_Line>[
          for (final e in splits)
            (
              text: textOf(e),
              local: false,
              on: e.occurredOn,
              at: e.createdAt,
              row: _Moment(paidBack: false, child: _splitRow(e, netOf, tagOf)),
            ),
          for (final x in settles)
            (
              text: [
                l10n.settleRowTitle(
                  plainRupees(x.paise),
                  splitDay(x.occurredOn),
                ),
                settlementWho(l10n, x, settleName),
                ?x.note,
              ].join(' '),
              local: false,
              on: x.occurredOn,
              at: x.createdAt,
              row: _Moment(
                paidBack: true,
                child: SettlementRow(
                  key: ValueKey('settle-row-${x.id}'),
                  settlement: x,
                  nameOf: settleName,
                ),
              ),
            ),
        ]..sort((a, b) {
          final c = b.on.compareTo(a.on);
          return c != 0 ? c : b.at.compareTo(a.at);
        });
    return (lines: history, any: true, cutoff: cutoff, after: after);
  }

  Widget _splitRow(
    Expense e,
    int? Function(Expense e) netOf,
    String Function(Expense e) tagOf,
  ) {
    final l10n = AppLocalizations.of(context);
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
        title: e.note ?? l10n.splitsExpenseFallback,
        subtitle: () {
          final date = formatIstDate(
            istDayStartUtc(
              e.occurredOn.year,
              e.occurredOn.month,
              e.occurredOn.day,
            ),
          );
          final tag = tagOf(e);
          return tag.isEmpty ? date : l10n.splitsTagDate(tag, date);
        }(),
        trailing: switch (netOf(e)) {
          null || 0 => AmountText(Paise(e.paise)),
          final n => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              BalanceAmount(n),
              Text(
                n > 0 ? l10n.splitsRowLent : l10n.splitsRowBorrowed,
                style: Theme.of(context).textTheme.labelSmall!.copyWith(
                  color: context.fincyColors.text2,
                ),
              ),
            ],
          ),
        },
        onTap: () => showSplitDetail(context, e.id),
      ),
    );
  }
}

/// One history entry: what a search matches, when it was, and its row.
typedef _Line = ({
  String text,
  bool local,
  DateTime on,
  DateTime at,
  Widget row,
});

/// A row on the line of moments: a square marks it, filled for money paid back.
class _Moment extends StatelessWidget {
  const _Moment({required this.paidBack, required this.child});

  final bool paidBack;
  final Widget child;

  static const double _mark = 13;
  static const double _gutter = 26;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Stack(
      children: [
        PositionedDirectional(
          start: _mark / 2,
          top: 0,
          bottom: 0,
          child: ColoredBox(
            color: colors.faint,
            child: const SizedBox(width: 1),
          ),
        ),
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          child: Center(
            child: Container(
              width: _mark,
              height: _mark,
              decoration: BoxDecoration(
                color: paidBack ? colors.text : colors.page,
                borderRadius: BorderRadius.circular(
                  SplitsTokens.historyMarkRadius,
                ),
                border: Border.all(
                  color: colors.text,
                  width: SplitsTokens.historyMarkStroke,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: _gutter),
          child: child,
        ),
      ],
    );
  }
}
