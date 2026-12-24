import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/morph.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/list_search.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/poster_text.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../insights/pattern_rows.dart';
import 'link_suggestion_card.dart';
import 'linked_group_widgets.dart';
import 'linked_providers.dart';
import 'open_payment_body.dart';

/// One group of linked payments (#105, #118): the person and the net up top,
/// the Received and Paid totals, every payment as its own row, and the answer
/// to give in a sticky bar.
///
/// A suggestion: a 48 dp checkbox on each row toggles it and the rest of the
/// row opens the payment (#130); ticks survive coming back. Unticked rows
/// dim and strike their amount; the net, totals, caption and the silver
/// "Club N payments" follow the ticks, and the bar reads "Pick 2 or more"
/// under two. "Select all" ticks everything; once all are ticked it reads
/// "Deselect all". A clubbed group has no ticks: a tap on a row opens that
/// payment, a close button takes it out (down to one unclubs), and the bar
/// offers Unclub and Add payment. A kept-separate group shows its rows only.
class LinkedGroupPage extends ConsumerWidget {
  const LinkedGroupPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final group = ref.watch(linkedGroupProvider(id));
    // A ledger change re-reads the group; keep the page (and its
    // ticks) on screen meanwhile.
    final body = group.when(
      skipLoadingOnReload: true,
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
          : switch (g.members.first.groupStatus) {
              GroupStatus.clubbed => _ClubbedBody(group: g),
              GroupStatus.suggested => _SuggestedBody(group: g),
              null => _SeparateBody(group: g),
            },
    );
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.linkedGroupTitle),
          // Loading, then the group; an answer turns one kind of group into
          // another. Each fades into the next.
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

/// Runs the answers of one group page: one at a time (a second tap while one
/// saves does nothing, and the bar is disabled), then the group and its
/// candidates are read again, because the ledger does not change until a
/// running read settles (#115).
mixin LinkedGroupAnswer<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool answering = false;

  Future<void> answer(
    int groupId,
    Future<void> Function(FincyEngine engine) run,
  ) async {
    if (answering) return;
    setState(() => answering = true);
    final ok = await answerLink(context, ref, run);
    if (ok) {
      ref
        ..invalidate(linkedGroupProvider(groupId))
        ..invalidate(groupCandidatesProvider(groupId));
    }
    if (mounted) setState(() => answering = false);
  }
}

/// "Received from Ravi" or "Paid to Ravi".
String linkedPaymentTitle(AppLocalizations l10n, LedgerEntry m, String name) =>
    m.direction == Direction.credit
    ? l10n.linkedReceivedFrom(name)
    : l10n.linkedPaidTo(name);

/// The hero and the totals of [included], the payments that count.
class LinkedSummary extends ConsumerWidget {
  const LinkedSummary({
    super.key,
    required this.group,
    required this.included,
    this.note,
  });

  /// What the group does to the totals, said under the net.
  final String? note;

  final LinkSuggestion group;
  final List<LedgerEntry> included;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (net, direction) = linkNet(included);
    final (received, paid) = linkTotals(included);
    final count = included.length;
    final range = linkedDateRange(
      group.members,
      l10n.localeName,
      thisYear: istNow(ref.watch(nowProvider)).year,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinkedHero(
          counterparty: group.counterparty,
          net: net,
          direction: direction,
          showNet: count > 0,
          caption: count == 0
              ? l10n.linkedCaptionNone
              : switch (direction) {
                  Direction.credit => l10n.linkedCaptionReceived(count, range),
                  Direction.debit => l10n.linkedCaptionPaid(count, range),
                  Direction.unknown => l10n.linkedCaptionSettled(count, range),
                },
        ),
        if (note case final note?) _Note(note),
        const SizedBox(height: Space.s16),
        LinkedTotals(received: received, paid: paid),
        const SizedBox(height: Space.s24),
      ],
    );
  }
}

/// The scrolling page over the sticky [bar], if any.
class _Layout extends StatelessWidget {
  const _Layout({required this.content, this.bar});

  final List<Widget> content;
  final Widget? bar;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Space.screen,
            Space.s16,
            Space.screen,
            Space.s16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: content,
          ),
        ),
      ),
      ?bar,
    ],
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s12),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.bodySmall!.copyWith(color: context.fincyColors.text2),
    ),
  );
}

Widget _gap(Widget row) => Padding(
  padding: const EdgeInsets.only(bottom: Space.s8),
  child: row,
);

/// A suggestion: tick the payments to club, then Club or Keep separate.
class _SuggestedBody extends ConsumerStatefulWidget {
  const _SuggestedBody({required this.group});

  final LinkSuggestion group;

  @override
  ConsumerState<_SuggestedBody> createState() => _SuggestedBodyState();
}

class _SuggestedBodyState extends ConsumerState<_SuggestedBody>
    with LinkedGroupAnswer<_SuggestedBody> {
  late Set<int> _chosen = _allIds();

  Set<int> _allIds() => {for (final m in widget.group.members) m.id};

  @override
  void didUpdateWidget(_SuggestedBody old) {
    super.didUpdateWidget(old);
    // Other payments (another group, or one that grew) start ticked; the
    // same payments read again keep the user's ticks.
    final before = {for (final m in old.group.members) m.id};
    if (!setEquals(before, _allIds())) _chosen = _allIds();
  }

  void _toggle(int id) => setState(() {
    _chosen = _chosen.contains(id)
        ? ({..._chosen}..remove(id))
        : {..._chosen, id};
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final group = widget.group;
    final ticked = [
      for (final m in group.members)
        if (_chosen.contains(m.id)) m,
    ];
    final all = ticked.length == group.members.length;
    final canClub = ticked.length >= linkMinChosen;
    return _Layout(
      content: [
        LinkedSummary(group: group, included: ticked),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                l10n.linkedPaymentsIn,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall!.copyWith(color: colors.text3),
              ),
            ),
            const SizedBox(width: Space.s8),
            Flexible(
              child: PatternTapTarget(
                key: const ValueKey('linked-select-all'),
                label: all ? l10n.linkedDeselectAll : l10n.linkedSelectAll,
                onTap: () => setState(() => _chosen = all ? {} : _allIds()),
                child: Text(
                  all ? l10n.linkedDeselectAll : l10n.linkedSelectAll,
                  style: Theme.of(context).textTheme.labelLarge!.copyWith(
                    color: colors.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s8),
        for (final m in group.members)
          _gap(
            LinkedPaymentRow(
              key: ValueKey('link-member-${m.id}'),
              entry: m,
              title: linkedPaymentTitle(l10n, m, group.counterparty),
              ticked: _chosen.contains(m.id),
              onToggle: () => _toggle(m.id),
            ),
          ),
        _Note(l10n.linkedSuggestedNote),
      ],
      bar: LinkedBottomBar(
        ghost: LinkedOutlineButton(
          key: const ValueKey('link-keep'),
          label: l10n.linkedKeepSeparate,
          onTap: answering
              ? null
              : () => answer(group.id, (e) => e.keepSeparate(group.id)),
        ),
        primary: LinkedSilverButton(
          key: const ValueKey('link-club'),
          label: canClub
              ? l10n.linkedClubPayments(ticked.length)
              : l10n.linkedPickTwoMore,
          onTap: canClub && !answering
              ? () => answer(
                  group.id,
                  (e) => e.clubGroup(group.id, memberTxnIds: {..._chosen}),
                )
              : null,
        ),
      ),
    );
  }
}

/// A group the user kept separate or unclubbed: its payments, each on its own,
/// and nothing to answer.
class _SeparateBody extends StatelessWidget {
  const _SeparateBody({required this.group});

  final LinkSuggestion group;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Layout(
      content: [
        LinkedSummary(group: group, included: group.members),
        for (final m in group.members)
          _gap(
            LinkedPaymentRow(
              key: ValueKey('linked-member-${m.id}'),
              entry: m,
              title: linkedPaymentTitle(l10n, m, group.counterparty),
            ),
          ),
        _Note(l10n.linkedSeparateNote),
      ],
    );
  }
}

/// A clubbed group (#112): every payment as its own row (a tap opens it) with
/// a button to take it out, and Unclub and Add payment in the bar.
class _ClubbedBody extends ConsumerStatefulWidget {
  const _ClubbedBody({required this.group});

  final LinkSuggestion group;

  @override
  ConsumerState<_ClubbedBody> createState() => _ClubbedBodyState();
}

class _ClubbedBodyState extends ConsumerState<_ClubbedBody>
    with LinkedGroupAnswer<_ClubbedBody> {
  LinkSuggestion get group => widget.group;

  Set<int> get _ids => {for (final m in group.members) m.id};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Layout(
      content: [
        LinkedSummary(
          group: group,
          included: group.members,
          note: l10n.linkedClubbedNote,
        ),
        PosterText(
          l10n.linkedPaymentsIn,
          style: Theme.of(context).textTheme.headlineMedium!,
        ),
        const SizedBox(height: Space.s8),
        for (final m in group.members)
          _gap(
            LinkedPaymentRow(
              key: ValueKey('linked-member-${m.id}'),
              entry: m,
              title: linkedPaymentTitle(l10n, m, group.counterparty),
              tiled: true,
            ),
          ),
      ],
      bar: LinkedBottomBar(
        stacked: true,
        ghost: FincyButton(
          key: const ValueKey('link-unclub'),
          label: l10n.linkedCountSeparately,
          kind: FincyButtonKind.text,
          onPressed: answering ? null : _unclub,
        ),
        primary: LinkedOutlineButton(
          key: const ValueKey('link-add'),
          label: l10n.linkedAddOrRemove,
          onTap: answering ? null : _members,
        ),
      ),
    );
  }

  Future<void> _unclub() async {
    final l10n = AppLocalizations.of(context);
    final yes = await confirmDestructive(
      context,
      title: l10n.linkedUnclubTitle,
      goes: l10n.linkedUnclubGoes,
      stays: l10n.linkedUnclubStays,
      note: l10n.linkedUnclubNote,
      confirmLabel: l10n.linkedUnclubConfirm,
      cancelLabel: l10n.linkedUnclubKeep,
      permanent: false,
    );
    if (!yes || !mounted) return;
    await answer(group.id, (e) => e.unclub(group.id));
  }

  /// The sheet hands back one change: a payment to add, or one to remove.
  Future<void> _members() async {
    final change = await showFincyBottomSheet<({int id, bool add})>(
      context,
      title: AppLocalizations.of(context).linkedPaymentsIn,
      builder: (_) => _Members(group: group),
    );
    if (change == null || !mounted) return;
    await answer(
      group.id,
      (e) => e.editGroup(
        group.id,
        memberTxnIds: change.add
            ? {..._ids, change.id}
            : (_ids..remove(change.id)),
      ),
    );
  }
}

/// The group's payments, each with a way out, and the ones that can join.
class _Members extends StatelessWidget {
  const _Members({required this.group});

  final LinkSuggestion group;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final m in group.members)
          Row(
            children: [
              Expanded(child: _Member(entry: m)),
              const SizedBox(width: Space.s8),
              Semantics(
                container: true,
                button: true,
                label: l10n.linkedRemovePayment,
                excludeSemantics: true,
                onTap: () => Navigator.pop(context, (id: m.id, add: false)),
                child: FincyButton(
                  key: ValueKey('link-remove-${m.id}'),
                  label: l10n.linkedRemove,
                  kind: FincyButtonKind.secondary,
                  expand: false,
                  onPressed: () =>
                      Navigator.pop(context, (id: m.id, add: false)),
                ),
              ),
            ],
          ),
        const SizedBox(height: Space.s24),
        Semantics(
          header: true,
          child: Text(
            l10n.linkedAddTitle,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: Space.s8),
        _Candidates(groupId: group.id),
      ],
    );
  }
}

/// A member in the sheet: the amount, then which way and when. A tap opens
/// the payment (#130).
class _Member extends StatelessWidget {
  const _Member({required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final received = entry.direction == Direction.credit;
    final when = l10n.linkedMemberWhen(
      received ? l10n.linkedTotalReceived : l10n.linkedTotalPaid,
      formatIstDate(entry.occurredAt),
      formatIstTime(entry.occurredAt),
    );
    return OpenPaymentBody(
      id: entry.id,
      label:
          '${formatRupees(entry.amount, sign: received ? AmountSign.income : AmountSign.spend)}, $when',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.minTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AmountText(
                entry.amount,
                size: AmountSize.small,
                sign: received ? AmountSign.income : AmountSign.spend,
                alignment: AlignmentDirectional.centerStart,
              ),
              Text(
                when,
                style: text.bodySmall!.copyWith(
                  color: context.fincyColors.soft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The payments the sheet offers: the add button returns the id, the rest of
/// a row opens the payment (#130).
class _Candidates extends ConsumerWidget {
  const _Candidates({required this.groupId});

  final int groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final candidates = ref.watch(groupCandidatesProvider(groupId));
    final body = _list(context, ref, candidates);
    // Loading, then the list: one fades into the other.
    return Morph(
      child: KeyedSubtree(key: ValueKey(body.runtimeType), child: body),
    );
  }

  Widget _list(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<LedgerEntry>> candidates,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final list = candidates.value;
    if (list == null && !candidates.hasError) {
      return LoadingState(message: l10n.homeLoading);
    }
    if (list == null || list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Text(
          list == null ? l10n.homeErrorMessage : l10n.linkedAddNone,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: colors.text2),
        ),
      );
    }
    return ListSearch<LedgerEntry>(
      items: list,
      text: (c) => [
        formatIstDate(c.occurredAt),
        formatRupees(
          c.amount,
          sign: c.direction == Direction.credit
              ? AmountSign.income
              : AmountSign.spend,
        ),
      ].join(' '),
      builder: (context, shown) => Column(
        children: [
          for (final c in shown)
            Row(
              children: [
                Expanded(
                  child: OpenPaymentBody(
                    key: ValueKey('candidate-open-${c.id}'),
                    id: c.id,
                    label: formatIstDate(c.occurredAt),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: Space.minTarget,
                      ),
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
                IconButton(
                  key: ValueKey('link-candidate-${c.id}'),
                  tooltip: l10n.linkedAddSemantics,
                  constraints: const BoxConstraints(
                    minWidth: Space.minTarget,
                    minHeight: Space.minTarget,
                  ),
                  icon: Icon(Icons.add_circle_outline, color: colors.text),
                  onPressed: () =>
                      Navigator.of(context).pop((id: c.id, add: true)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
