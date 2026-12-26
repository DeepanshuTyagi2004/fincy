import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/list_search.dart';
import '../../widgets/search_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../balance/balance_gaps.dart';
import '../linked/linked_providers.dart';
import '../shell/fincy_snack.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';
import 'answer_question.dart';
import 'ask_row.dart';
import 'asks.dart';
import 'period_label.dart';
import 'question_when.dart';
import 'sorting_providers.dart';
import '../../widgets/poster_text.dart';

/// Every open question as a list (`/just-paid`), the same ones Home stacks.
///
/// The order is as it was when the page opened, so an answer never reshuffles
/// it; a payment question that arrives meanwhile waits for the next visit.
/// "Later" moves a question to the end.
class JustPaidPage extends ConsumerStatefulWidget {
  const JustPaidPage({super.key, this.questionKey, this.period, this.also});

  /// Opens the page with this question (`?q=`) first; the rest follow in
  /// their usual order. A key that is not in the list changes nothing.
  final String? questionKey;

  /// Only this period's payments (`?from=&to=`, the month warning). Null is
  /// everything Home asks.
  final QuestionPeriod? period;

  /// A second span asked about with [period] (`?from2=&to2=`).
  final QuestionPeriod? also;

  @override
  ConsumerState<JustPaidPage> createState() => _JustPaidPageState();
}

/// A question keeps its place while its newest payment changes.
String _placeOf(Ask ask) => switch (ask) {
  PaymentAsk(:final question) => question.key,
  _ => ask.key,
};

class _JustPaidPageState extends ConsumerState<JustPaidPage> {
  /// The places shown, in order; null until the questions first load.
  List<String>? _order;

  /// Narrows the rows shown; the count and "all done" cover them all.
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// What a row shows, to search by. A hidden amount is not searchable.
  String _rowText(AppLocalizations l10n, Ask ask) {
    final masked = ref.read(maskAmountsProvider);
    String money(Paise amount) => masked ? '' : formatRupees(amount);
    final now = ref.read(nowProvider);
    return switch (ask) {
      PaymentAsk(:final question) => [
        question.shown.payeeLabelText(l10n),
        questionWhen(l10n, question.shown.occurredAt, now),
        if (question.count > 1) l10n.askPayments(question.count),
        money(question.shown.amount),
        if (question.guess case final guess?) categoryLabel(l10n, guess),
      ],
      LinkAsk(:final suggestion) => [
        suggestion.counterparty,
        l10n.askPayments(suggestion.members.length),
        money(suggestion.net),
      ],
      GapAsk(:final gap) => [
        l10n.askGapAccount(gap.bank, gap.accountLast4),
        balanceGapWindow(context, gap, now),
        money(gap.amount),
      ],
    }.join(' ');
  }

  /// Payment questions answered here, with what was chosen. They do not come
  /// back (a just-once answer leaves older payments of the payee behind)
  /// unless undone.
  final _answered = <String, ({CategoryQuestion q, String category})>{};

  /// Payments sorted so far (a whole payee for "Always", else one), and the
  /// answers that wrote no rule: after one the done screen promises nothing.
  final _sorts = <String, int>{};
  final _once = <String>{};

  List<Ask> _asks(List<CategoryQuestion> questions) => widget.period == null
      ? watchAsks(ref)
      : [for (final q in questions) PaymentAsk(q)];

  List<Ask> _ordered(List<Ask> asks) {
    var order = _order;
    if (order == null) {
      final first = widget.questionKey;
      order = _order = [
        for (final a in asks)
          if (_placeOf(a) == first) _placeOf(a),
        for (final a in asks)
          if (_placeOf(a) != first) _placeOf(a),
      ];
    } else {
      // Linked and balance reads may land after the payments.
      for (final a in asks) {
        if (a is! PaymentAsk && !order.contains(a.key)) order.add(a.key);
      }
    }
    final byPlace = {for (final a in asks) _placeOf(a): a};
    return [
      for (final place in order)
        if (!_answered.containsKey(place)) ?byPlace[place],
    ];
  }

  void _toBack(String place) => setState(() {
    _order!
      ..remove(place)
      ..add(place);
  });

  Future<void> _later(Ask ask) async {
    if (ask case PaymentAsk(:final question)) {
      await snoozeQuestion(ref, question);
    }
    if (mounted) _toBack(_placeOf(ask));
  }

  Future<void> _answer(
    CategoryQuestion q,
    String category, {
    required bool always,
  }) async {
    final rule = always && q.rulePattern != null;
    void forget() {
      if (!mounted) return;
      setState(() {
        _answered.remove(q.key);
        _sorts.remove(q.key);
        _once.remove(q.key);
      });
    }

    // Taken off the list at once, so a second tap cannot answer it twice.
    setState(() {
      _answered[q.key] = (q: q, category: category);
      _sorts[q.key] = rule ? q.count : 1;
      if (!rule) _once.add(q.key);
    });
    var applied = false;
    try {
      applied = await answerQuestion(
        ref,
        Overlay.of(context, rootOverlay: true),
        q,
        category,
        always: always,
        period: widget.period,
        also: widget.also,
        onUndo: forget,
      );
    } finally {
      if (!applied) forget();
    }
  }

  /// [below] is under the row's mask, so the sheet hides what the row hides.
  Future<void> _change(BuildContext below, CategoryQuestion q) async {
    final l10n = AppLocalizations.of(context);
    final choice = await pickCategory(
      below,
      q,
      why: q.guess == null ? l10n.justPaidNoGuess : guessWhy(l10n, q),
      onSplit: () => splitFromQuestion(context, q),
    );
    if (choice == null || !mounted) return;
    await _answer(q, choice.category, always: choice.always);
  }

  Future<void> _link(LinkSuggestion s, {required bool club}) async {
    final overlay = Overlay.of(context, rootOverlay: true);
    final l10n = AppLocalizations.of(context);
    final ok = await answerLink(
      context,
      ref,
      (engine) => club
          ? engine.clubGroup(
              s.id,
              memberTxnIds: {for (final m in s.members) m.id},
            )
          : engine.keepSeparate(s.id),
    );
    if (ok) {
      showFincyIsland(
        overlay,
        club ? l10n.linkedCountedAsOne : l10n.linkedKeptApart,
      );
    }
  }

  Widget _row(BuildContext context, Ask ask) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final place = _placeOf(ask);
    final later = laterAction(l10n, place, () => unawaited(_later(ask)));
    switch (ask) {
      case PaymentAsk(:final question):
        final guess = question.guess;
        return AskRow(
          key: ValueKey('ask-row-$place'),
          leading: TxnTile(entry: question.shown),
          who: question.shown.payeeLabelText(l10n),
          when: [
            questionWhen(l10n, question.shown.occurredAt, now),
            if (question.count > 1) l10n.askPayments(question.count),
          ].join(' · '),
          amount: askMoney(context, question.shown.amount),
          question: guess == null
              ? l10n.justPaidWhatWasIt
              : l10n.justPaidCategoryQuestion(categoryLabel(l10n, guess)),
          why: guess == null ? l10n.justPaidNoGuess : guessWhy(l10n, question),
          onOpen: () => context.push(Routes.txn(question.shown.id)),
          actions: [
            if (guess != null) ...[
              (
                key: ValueKey('yes-$place'),
                label: l10n.justPaidYes,
                onPressed: () => unawaited(
                  _answer(
                    question,
                    guess,
                    always: question.rulePattern != null,
                  ),
                ),
              ),
              (
                key: ValueKey('change-$place'),
                label: l10n.justPaidChange,
                onPressed: () => unawaited(_change(context, question)),
              ),
            ] else
              (
                key: ValueKey('pick-$place'),
                label: l10n.justPaidPick,
                onPressed: () => unawaited(_change(context, question)),
              ),
            (
              key: ValueKey('split-$place'),
              label: l10n.justPaidSplit,
              onPressed: () => splitFromQuestion(context, question),
            ),
            later,
          ],
        );
      case LinkAsk(:final suggestion):
        return AskRow(
          key: ValueKey('ask-row-$place'),
          who: suggestion.counterparty,
          when: l10n.askPayments(suggestion.members.length),
          question: l10n.askLinkTitle(
            suggestion.members.length,
            suggestion.counterparty,
          ),
          why: askLinkBody(context, suggestion),
          actions: [
            (
              key: ValueKey('club-$place'),
              label: l10n.linkedCountAsOne(suggestion.members.length),
              onPressed: () => unawaited(_link(suggestion, club: true)),
            ),
            (
              key: ValueKey('keep-$place'),
              label: l10n.linkedKeepSeparate,
              onPressed: () => unawaited(_link(suggestion, club: false)),
            ),
            (
              key: ValueKey('see-$place'),
              label: l10n.askSeeLinked,
              onPressed: () =>
                  context.push(Routes.linkedGroupOf(suggestion.id)),
            ),
            later,
          ],
        );
      case GapAsk(:final gap):
        return AskRow(
          key: ValueKey('ask-row-$place'),
          who: l10n.askGapAccount(gap.bank, gap.accountLast4),
          when: balanceGapWindow(context, gap, now),
          question: gap.direction == Direction.credit
              ? l10n.askGapReceived(askMoney(context, gap.amount))
              : l10n.askGapSpent(askMoney(context, gap.amount)),
          why: l10n.balanceGapMessageWhy,
          onOpen: () => context.push(Routes.balanceChecks),
          actions: [
            (
              key: ValueKey('add-$place'),
              label: l10n.balanceGapAdd,
              onPressed: () => addBalanceGap(context, gap),
            ),
            (
              key: ValueKey('not-now-$place'),
              label: l10n.balanceGapNotNow,
              onPressed: () => unawaited(dismissBalanceGap(ref, gap)),
            ),
            later,
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final all = ref.watch(questionsFor(widget.period, widget.also));
    final body = all.whenKept(
      loading: () => LoadingState(message: l10n.homeLoading),
      error: (_, _) => ErrorState(
        title: l10n.homeErrorTitle,
        message: l10n.homeErrorMessage,
        actionLabel: l10n.homeErrorRetry,
        onAction: () =>
            ref.invalidate(questionsFor(widget.period, widget.also)),
        pinAction: true,
      ),
      data: (questions) => _body(context, l10n, _ordered(_asks(questions))),
    );
    // "Hide amounts on Home" covers these rows: they are Home's questions.
    return AmountMaskScope(
      child: FincyScaffold(
        body: Morph(
          fill: true,
          child: KeyedSubtree(key: ValueKey(body.runtimeType), child: body),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n, List<Ask> open) {
    final colors = context.fincyColors;
    final inset = FincyContentInset.of(context);
    final period = widget.period;
    final query = _search.text.trim();
    final shown = query.isEmpty
        ? open
        : [
            for (final ask in open)
              if (matchesSearch(_rowText(l10n, ask), query)) ask,
          ];
    final rows = {for (final ask in shown) _placeOf(ask): ask};
    return Column(
      children: [
        FincyScreenHeader(title: l10n.justPaidTitle),
        Expanded(
          child: ListView(
            padding: EdgeInsets.only(
              left: Space.screen,
              right: Space.screen,
              bottom: inset + Space.s16,
            ),
            children: [
              if (period != null)
                Semantics(
                  header: true,
                  child: Text(
                    l10n.justPaidPeriodTitle(
                      periodsLabel(l10n, period, widget.also),
                    ),
                    key: const ValueKey('just-paid-period-title'),
                    style: FincyType.body.copyWith(color: colors.text),
                  ),
                ),
              Reveal(
                child: open.isEmpty
                    ? PeekMask(
                        child: Builder(
                          builder: (context) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _done(context, l10n),
                          ),
                        ),
                      )
                    : null,
              ),
              Reveal(
                child: open.isEmpty
                    ? null
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.justPaidOpenCount(open.length),
                            style: FincyType.p.copyWith(color: colors.soft),
                          ),
                          if (open.length >= ListSearch.defaultMinimum ||
                              query.isNotEmpty) ...[
                            const SizedBox(height: Space.s12),
                            FincySearchField(
                              fieldKey: const ValueKey('list-search'),
                              controller: _search,
                              hint: l10n.listSearchHint,
                              onChanged: (_) => setState(() {}),
                            ),
                          ],
                        ],
                      ),
              ),
              Reveal(
                child: open.isNotEmpty && shown.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Space.s24,
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            l10n.listSearchNone(query),
                            key: const ValueKey('list-search-none'),
                            textAlign: TextAlign.center,
                            style: FincyType.p.copyWith(color: colors.soft),
                          ),
                        ),
                      )
                    : null,
              ),
              // One place per question, so an answered one closes up.
              for (final place in _order!)
                Reveal(
                  key: ValueKey('place-$place'),
                  child: rows[place] == null
                      ? null
                      : PeekMask(
                          key: ValueKey('peek-$place'),
                          child: Builder(
                            builder: (context) => _row(context, rows[place]!),
                          ),
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// All answered: how many were sorted and what changed.
  List<Widget> _done(BuildContext context, AppLocalizations l10n) {
    final colors = context.fincyColors;
    final sorted = _sorts.values.fold(0, (a, b) => a + b);
    return [
      const SizedBox(height: Space.s32),
      Semantics(
        header: true,
        liveRegion: true,
        child: PosterText(
          l10n.justPaidAllCaughtUp,
          style: FincyType.say48.copyWith(color: colors.text),
        ),
      ),
      const SizedBox(height: Space.s12),
      Text(
        sorted > 0 && _once.isEmpty
            ? l10n.justPaidAllCaughtUpRules(sorted)
            : l10n.justPaidAllCaughtUpBody(sorted),
        style: FincyType.body.copyWith(color: colors.soft),
      ),
      const SizedBox(height: Space.s24),
      for (final MapEntry(value: (:q, :category)) in _answered.entries)
        ListRow(
          leading: TxnTile(entry: q.shown),
          title: q.shown.payeeLabelText(l10n),
          subtitle: categoryLabel(l10n, category),
          trailing: Text(
            askMoney(context, q.shown.amount),
            style: FincyType.amount.copyWith(color: colors.text),
          ),
          onTap: () => context.push(Routes.txn(q.shown.id)),
        ),
      const SizedBox(height: Space.s24),
      FincyButton(
        label: l10n.justPaidBackHome,
        onPressed: () =>
            context.canPop() ? context.pop() : context.go(Routes.home),
      ),
    ];
  }
}
