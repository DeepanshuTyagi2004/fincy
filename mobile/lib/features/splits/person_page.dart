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
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/rings.dart';
import '../../widgets/satellite.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'invite_to_fincy_sheet.dart';
import 'pending_people.dart';
import 'person_view.dart';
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
            ..invalidate(pendingPeopleProvider)
            ..invalidate(groupDetailProvider)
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
          : _Content(person: view, groupId: groupId),
    );

    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(title: l10n.splitsBalanceTitle),
          Expanded(child: body),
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
  bool _loading = false;
  bool _pageFailed = false;

  /// Bumped when the first page is read again: a page still on its way for
  /// the old list is dropped when it arrives.
  int _generation = 0;

  Future<void> _loadMore(ExpensePage first) async {
    final before = _nextKnown ? _next : first.nextBefore;
    if (before == null || _loading) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _pageFailed = false;
    });
    try {
      final page = await ref
          .read(splitsRepositoryProvider)
          .expenses(withUserId: person.id, groupId: groupId, before: before);
      if (!mounted || generation != _generation) return;
      setState(() {
        _more.addAll(page.items);
        _next = page.nextBefore;
        _nextKnown = true;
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
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final net = person.net;
    final sentence = net > 0
        ? l10n.splitsOwesYouAmount(person.name, formatRupees(Paise(net)))
        : net < 0
        ? l10n.splitsYouOweAmount(person.name, formatRupees(Paise(-net)))
        : l10n.splitsSettledWith(person.name);

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (first != null && n.metrics.extentAfter < 300 && !_pageFailed) {
          unawaited(_loadMore(first));
        }
        return false;
      },
      child: PinnedBody(
        actions: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Someone not on Fincy yet can be invited from here.
            if (person.pending) ...[
              FincyButton(
                key: const ValueKey('person-invite'),
                label: l10n.inviteToFincyTitle,
                kind: FincyButtonKind.secondary,
                onPressed: () => showInviteToFincy(
                  context,
                  name: person.name,
                  phone: person.phone!,
                ),
              ),
              const SizedBox(height: Space.s12),
            ],
            FincyButton(
              kind: FincyButtonKind.outline,
              label: l10n.splitsSettleUp,
              onPressed: () =>
                  context.push(Routes.settleOf(person.id, groupId: groupId)),
            ),
          ],
        ),
        hero: Center(
          child: Rings(
            size: SplitsTokens.settleRings,
            ringCount: 2,
            center: PersonOrb(
              id: person.id,
              hue: person.hue,
              size: SplitsTokens.personOrb,
            ),
            satellites: [
              RingSatellite(
                angle: SplitsTokens.personMeAngle,
                child: PersonOrb(id: 'me', size: SplitsTokens.chipRingOrb),
              ),
              if (net != 0)
                RingSatellite(
                  angle: SplitsTokens.personChipAngle,
                  child: Satellite(
                    label: balanceCaption(l10n, net),
                    value:
                        '${net > 0 ? '+' : '−'}${formatRupees(Paise(net.abs()))}',
                  ),
                ),
            ],
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Space.s16),
            Text(
              person.name,
              textAlign: TextAlign.center,
              style: text.titleLarge,
            ),
            const SizedBox(height: Space.s4),
            Text(
              person.pending
                  ? l10n.splitsPendingPhone(person.phone!)
                  : sentence,
              textAlign: TextAlign.center,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
            if (person.pending) ...[
              Text(
                sentence,
                textAlign: TextAlign.center,
                style: text.bodyMedium!.copyWith(color: colors.text2),
              ),
            ],
            const SizedBox(height: Space.s12),
            Center(
              child: BalanceAmount(
                net,
                size: AmountSize.hero,
                alignment: Alignment.center,
              ),
            ),
            if (person.history.isNotEmpty) ...[
              const SizedBox(height: Space.s24),
              SectionHeader(title: l10n.splitsHistory),
              const SizedBox(height: Space.s12),
              FincyCard(
                child: Column(
                  children: separated([
                    for (final e in person.history)
                      SplitRowActions(
                        key: ValueKey(
                          'local-entry-${e.at.microsecondsSinceEpoch}',
                        ),
                        local: true,
                        title: e.note ?? l10n.splitsExpenseFallback,
                        paise: e.paise,
                        onDelete: () => deleteLocalEntry(ref, e),
                        builder: (actions) => OrbRow(
                          actions: actions,
                          leading: Icon(
                            e.paise > 0
                                ? Icons.call_made_rounded
                                : Icons.check_rounded,
                            color: colors.text2,
                          ),
                          title: e.note ?? l10n.splitsExpenseFallback,
                          subtitle: formatIstDate(e.at),
                          trailing: BalanceAmount(e.paise),
                        ),
                      ),
                  ]),
                ),
              ),
            ],
            if (!person.pending) ..._splitsSection(context, first),
          ],
        ),
      ),
    );
  }

  List<Widget> _splitsSection(BuildContext context, ExpensePage? first) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final splits = [
      for (final e in [...?first?.items, ..._more])
        if (!e.deleted && !_gone.contains(e.id)) e,
    ];
    if (splits.isEmpty && !_loading) return const [];
    return [
      const SizedBox(height: Space.s24),
      SectionHeader(title: l10n.splitsPersonSplitsHeader),
      const SizedBox(height: Space.s12),
      FincyCard(
        child: Column(
          children: separated([
            for (final e in splits)
              SplitRowActions(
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
                  leading: Icon(
                    Icons.receipt_long_outlined,
                    size: Sizes.tileIcon,
                    color: colors.text,
                  ),
                  title: e.note ?? l10n.splitsExpenseFallback,
                  subtitle: formatIstDate(
                    istDayStartUtc(
                      e.occurredOn.year,
                      e.occurredOn.month,
                      e.occurredOn.day,
                    ),
                  ),
                  trailing: AmountText(Paise(e.paise)),
                  onTap: () => showSplitDetail(context, e.id),
                ),
              ),
          ]),
        ),
      ),
      if (_loading)
        const Padding(
          padding: EdgeInsets.only(top: Space.s16),
          child: Center(child: CircularProgressIndicator()),
        ),
      if (_pageFailed && first != null)
        Padding(
          padding: const EdgeInsets.only(top: Space.s8),
          child: TextButton(
            onPressed: () => _loadMore(first),
            child: Text(l10n.splitsErrorRetry),
          ),
        ),
    ];
  }
}
