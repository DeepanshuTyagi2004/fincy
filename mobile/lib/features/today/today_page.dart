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
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_search.dart';
import '../calendar/day_payments.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../../widgets/silk_panel.dart';
import '../calendar/calendar_providers.dart';
import '../linked/linked_providers.dart';
import '../shell/fincy_snack.dart';
import '../sorting/answer_question.dart' show guessWhy, splitFromQuestion;
import '../sorting/ask_row.dart';
import '../sorting/asks.dart';
import '../sorting/question_when.dart';
import '../transaction/entry_display.dart';
import '../transaction/transaction_row.dart';
import '../transaction/txn_tile.dart';
import 'answer_today.dart';
import 'today_providers.dart';
import '../../widgets/poster_text.dart';

/// Today's payments against a usual day (`/today`): the ones still to sort are
/// asked first (the one with [startId] on top), then every payment of the day.
/// "Looks right" marks what Fincy sorted as seen; once nothing waits, the day's
/// receipt shows.
class TodayPage extends ConsumerStatefulWidget {
  const TodayPage({super.key, this.startId});

  final int? startId;

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

/// The median of the daily totals of the month's days before [today]; null on
/// the first of the month or when that is nothing.
Paise? usualDay(Map<int, Paise> spend, int today) {
  final before = [for (var d = 1; d < today; d++) spend[d]?.value ?? 0]..sort();
  if (before.isEmpty) return null;
  final half = before.length ~/ 2;
  final median = before.length.isOdd
      ? before[half]
      : (before[half - 1] + before[half]) ~/ 2;
  return median == 0 ? null : Paise(median);
}

class _TodayPageState extends ConsumerState<TodayPage> {
  Future<void> _answer(
    TodayPayment p,
    String category, {
    required bool always,
  }) => answerToday(
    ref,
    Overlay.of(context, rootOverlay: true),
    p,
    category: category,
    always: always,
  );

  /// [below] is under the page's mask, so the sheet hides what the page hides.
  Future<void> _change(BuildContext below, TodayPayment p) async {
    final choice = await pickCategory(below, p.question);
    if (choice == null || !mounted) return;
    await _answer(p, choice.category, always: choice.always);
  }

  /// Set while [_looksRight] writes: a second tap would capture the payments
  /// as handled already, and its Undo would restore nothing.
  bool _confirming = false;

  /// Marks every sorted payment handled, with one Undo for all of them.
  Future<void> _looksRight(List<TodayPayment> sorted) async {
    if (_confirming) return;
    _confirming = true;
    final engine = ref.read(engineProvider);
    final overlay = Overlay.of(context, rootOverlay: true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      final before = [
        for (final p in sorted) await engine.captureAnswer(p.entry.id),
      ];
      for (final p in sorted) {
        await engine.markHandled(p.entry.id, HandledHow.yes);
      }
      showFincyIsland(
        overlay,
        l10n.todayConfirmed(sorted.length),
        actionLabel: l10n.justPaidUndo,
        onAction: () async {
          for (final answer in before) {
            await engine.restoreAnswer(answer);
          }
        },
      );
    } on Object {
      showFincySnack(messenger, l10n.txnSaveFailed);
    } finally {
      _confirming = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget frame(Widget body) => FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.transactionsToday),
          Expanded(
            // Loading gives way to the day, the day to its receipt.
            child: Morph(
              fill: true,
              child: KeyedSubtree(
                key: ValueKey(body.key ?? body.runtimeType),
                child: body,
              ),
            ),
          ),
        ],
      ),
    );
    final loading = LoadingState(message: l10n.homeLoading);
    // "Hide amounts on Home" covers Today too: it was a section of Home.
    return AmountMaskScope(
      child: Builder(
        // The first read's empty list must not read as "all caught up".
        builder: (context) => frame(
          ref.watch(firstReadProvider)
              ? loading
              : ref
                    .watch(todayPaymentsProvider)
                    .whenKept(
                      loading: () => loading,
                      error: (_, _) => ErrorState(
                        title: l10n.homeErrorTitle,
                        message: l10n.homeErrorMessage,
                        actionLabel: l10n.homeErrorRetry,
                        onAction: () => ref.invalidate(todayPaymentsProvider),
                        pinAction: true,
                      ),
                      data: (open) => _body(context, open),
                    ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, List<TodayPayment> open) {
    final now = ref.watch(nowProvider);
    final ist = istNow(now);
    final from = istDayStartUtc(ist.year, ist.month, ist.day);
    final to = istDayStartUtc(ist.year, ist.month, ist.day + 1);
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    final today = [
      for (final e in withoutClubbedMembers(ledger))
        if (!e.occurredAt.isBefore(from) && e.occurredAt.isBefore(to)) e,
    ];
    final spend =
        ref.watch(monthSpendProvider(istYearMonth(now))).value ??
        const <int, Paise>{};
    final total = spend[ist.day] ?? const Paise(0);
    final usual = usualDay(spend, ist.day);
    final inset = FincyContentInset.of(context);
    final padding = EdgeInsets.only(
      left: Space.screen,
      right: Space.screen,
      bottom: inset + Space.s16,
    );
    if (open.isEmpty) {
      return ListView(
        key: const ValueKey('receipt'),
        padding: padding,
        children: _receipt(context, today, total, usual),
      );
    }

    final l10n = AppLocalizations.of(context);
    final unsorted = [
      for (final p in open)
        if (!p.sorted) p,
    ];
    final at = unsorted.indexWhere(
      (p) => p.entry.id == widget.startId && !p.question.snoozed,
    );
    if (at > 0) unsorted.insert(0, unsorted.removeAt(at));
    final sorted = [
      for (final p in open)
        if (p.sorted) p,
    ];
    final linked = linkedCounts(ledger);
    // Each payment of the day shows once: asked, sorted by someone, or plain.
    final openIds = {for (final p in open) p.entry.id};
    final rest = [
      for (final e in today)
        if (!openIds.contains(e.id)) e,
    ];
    final lines = <({LedgerEntry entry, Widget row})>[
      for (final p in unsorted) (entry: p.entry, row: _row(context, p, now)),
      for (final p in sorted)
        (entry: p.entry, row: _sortedRow(context, p, now)),
      for (final e in rest)
        (
          entry: e,
          row: TransactionRow(
            key: ValueKey('today-${e.id}'),
            entry: e,
            now: now,
            linkedCount: linked[e.groupId],
            underDay: true,
          ),
        ),
    ];
    // The card sits closer to the edges than the rows under it.
    const rows = EdgeInsets.symmetric(horizontal: Space.s8);
    return ListView(
      padding: padding.copyWith(left: Space.s12, right: Space.s12),
      children: [
        PeekMask(
          child: _DayCard(now: now, total: total, usual: usual),
        ),
        const SizedBox(height: Space.s24),
        Padding(
          padding: rows,
          child: SectionHeader(title: l10n.askPayments(today.length)),
        ),
        Padding(
          padding: rows,
          child: // An answered row closes up.
          MorphSize(
            child: ListSearch<({LedgerEntry entry, Widget row})>(
              items: lines,
              text: (line) => paymentSearchText(
                l10n,
                line.entry,
                masked: AmountMask.of(context),
                linkedCount: linked[line.entry.groupId],
              ),
              builder: (context, shown) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final line in shown) line.row],
              ),
            ),
          ),
        ),
        Reveal(
          child: sorted.isEmpty
              ? null
              : Padding(
                  padding: rows.copyWith(top: Space.s16),
                  child: FincyButton(
                    key: const ValueKey('today-looks-right'),
                    label: l10n.todayLooksRight,
                    onPressed: () => unawaited(_looksRight(sorted)),
                  ),
                ),
        ),
      ],
    );
  }

  /// A payment already sorted: who sorted it, and a way to change it.
  Widget _sortedRow(BuildContext context, TodayPayment p, DateTime now) {
    final l10n = AppLocalizations.of(context);
    final id = p.entry.id;
    final category = categoryLabel(l10n, p.entry.pick);
    return AskRow(
      key: ValueKey('today-sorted-$id'),
      leading: TxnTile(entry: p.entry),
      who: p.entry.payeeLabelText(l10n),
      when: questionWhen(l10n, p.entry.occurredAt, now),
      amount: askMoney(context, p.entry.amount),
      question: sortedByUser(p)
          ? l10n.todaySortedByYou(category)
          : l10n.todaySortedByFincy(category),
      why: '',
      onOpen: () => context.push(Routes.txn(id)),
      actions: [
        (
          key: ValueKey('change-$id'),
          label: l10n.justPaidChange,
          onPressed: () => unawaited(_changeSorted(context, p)),
        ),
        (
          key: ValueKey('split-$id'),
          label: l10n.justPaidSplit,
          onPressed: () => splitFromQuestion(context, p.question),
        ),
      ],
    );
  }

  Future<void> _changeSorted(BuildContext below, TodayPayment p) async {
    final choice = await pickCategory(below, p.question);
    if (choice == null || !mounted) return;
    await applyToday(
      ref,
      Overlay.of(context, rootOverlay: true),
      p,
      choice.category,
      choice.always,
    );
  }

  Widget _row(BuildContext context, TodayPayment p, DateTime now) {
    final l10n = AppLocalizations.of(context);
    final id = p.entry.id;
    final q = p.question;
    final guess = q.guess;
    return AskRow(
      key: ValueKey('today-ask-$id'),
      leading: TxnTile(entry: p.entry),
      who: p.entry.payeeLabelText(l10n),
      when: questionWhen(l10n, p.entry.occurredAt, now),
      amount: askMoney(context, p.entry.amount),
      question: guess == null
          ? l10n.justPaidWhatWasIt
          : l10n.justPaidCategoryQuestion(categoryLabel(l10n, guess)),
      why: guess == null ? l10n.justPaidNoGuess : guessWhy(l10n, q),
      onOpen: () => context.push(Routes.txn(id)),
      actions: [
        if (guess != null) ...[
          (
            key: ValueKey('yes-$id'),
            label: l10n.justPaidYes,
            onPressed: () =>
                unawaited(_answer(p, guess, always: q.rulePattern != null)),
          ),
          (
            key: ValueKey('change-$id'),
            label: l10n.justPaidChange,
            onPressed: () => unawaited(_change(context, p)),
          ),
        ] else
          (
            key: ValueKey('pick-$id'),
            label: l10n.justPaidPick,
            onPressed: () => unawaited(_change(context, p)),
          ),
        (
          key: ValueKey('split-$id'),
          label: l10n.justPaidSplit,
          onPressed: () => splitFromQuestion(context, q),
        ),
        laterAction(
          l10n,
          '$id',
          () => unawaited(ref.read(engineProvider).snoozeToday(id)),
        ),
      ],
    );
  }

  List<Widget> _receipt(
    BuildContext context,
    List<LedgerEntry> today,
    Paise total,
    Paise? usual,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final ist = istNow(ref.watch(nowProvider));
    Widget line(String name, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (strong ? FincyType.heading : FincyType.p).copyWith(
                color: colors.text,
              ),
            ),
          ),
          const SizedBox(width: Space.s12),
          Text(
            value,
            style: (strong ? FincyType.heading : FincyType.p).copyWith(
              color: colors.text,
            ),
          ),
        ],
      ),
    );
    return [
      const SizedBox(height: Space.s32),
      Semantics(
        header: true,
        liveRegion: true,
        child: PosterText(
          l10n.todayAllCaughtUp,
          style: FincyType.say48.copyWith(color: colors.text),
        ),
      ),
      const SizedBox(height: Space.s12),
      Text(
        today.isEmpty
            ? l10n.todayAllCaughtUpBody(0)
            : l10n.todayDealt(today.length),
        style: FincyType.body.copyWith(color: colors.soft),
      ),
      if (today.isNotEmpty)
        PeekMask(
          child: Builder(
            builder: (context) {
              // The lines above the total are exactly what it adds up.
              bool counts(LedgerEntry e) =>
                  e.ledgerClass == LedgerClass.spend && !e.excluded;
              final apart = [
                for (final e in today)
                  if (!counts(e)) e,
              ];
              String amount(LedgerEntry e) => askMoney(context, e.amount);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: Space.s24),
                  // A receipt's torn edge.
                  Text(
                    '- ' * 80,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    softWrap: false,
                    semanticsLabel: '',
                    style: FincyType.s.copyWith(color: colors.faint),
                  ),
                  for (final e in today)
                    if (counts(e)) line(e.payeeLabelText(l10n), amount(e)),
                  Divider(color: colors.line),
                  line(l10n.todayTotal, askMoney(context, total), strong: true),
                  if (usual != null)
                    line(l10n.todayUsualDay, askMoney(context, usual)),
                  if (apart.isNotEmpty) ...[
                    const SizedBox(height: Space.s16),
                    Text(
                      l10n.todayNotCounted,
                      style: FincyType.s.copyWith(color: colors.soft),
                    ),
                    for (final e in apart)
                      line(e.payeeLabelText(l10n), switch (e.txnKind) {
                        TxnKind.selfTransfer ||
                        TxnKind.cardBill => '$transferArrow${amount(e)}',
                        _ when e.direction == Direction.credit =>
                          '+${amount(e)}',
                        _ => amount(e),
                      }),
                  ],
                ],
              );
            },
          ),
        ),
      const SizedBox(height: Space.s32),
      FincyButton(
        label: l10n.justPaidBackHome,
        onPressed: () =>
            context.canPop() ? context.pop() : context.go(Routes.home),
      ),
      const SizedBox(height: Space.s8),
      FincyButton(
        key: const ValueKey('today-calendar'),
        label: l10n.insightsOpenCalendar,
        kind: FincyButtonKind.secondary,
        onPressed: () => context.push(Routes.calendarOf(ist.year, ist.month)),
      ),
    ];
  }
}

/// The date and the day's total on silk, with today and a usual day as bars.
class _DayCard extends StatelessWidget {
  const _DayCard({required this.now, required this.total, this.usual});

  final DateTime now;
  final Paise total;
  final Paise? usual;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final ist = istNow(now);
    final usual = this.usual;
    final date = l10n.calendarDayTitle(
      weekdayName(ist.weekday, locale, full: true),
      '${ist.day}',
      monthName(ist.month, locale),
    );
    return SilkPanel(
      child: Builder(
        builder: (context) {
          final colors = context.fincyColors;
          final soft = FincyType.s.copyWith(color: colors.soft);
          // Hidden amounts show no bars: their lengths give the ratio away.
          final masked = AmountMask.of(context);
          final most = usual != null && usual.value > total.value
              ? usual.value
              : total.value;
          Widget bar(String name, int paise) => Padding(
            padding: const EdgeInsets.only(top: Space.s8),
            child: Row(
              children: [
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(Space.s48),
                  child: Text(name, style: soft),
                ),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: most == 0 ? 0 : paise / most,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.text,
                        borderRadius: BorderRadius.circular(Radii.pill),
                      ),
                      child: const SizedBox(height: Space.s8),
                    ),
                  ),
                ),
              ],
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(date, style: soft),
              const SizedBox(height: Space.s8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  askMoney(context, total),
                  key: const ValueKey('today-total'),
                  style: FincyType.n74.copyWith(color: colors.text),
                ),
              ),
              // A peek at hidden amounts opens the comparison.
              Reveal(
                child: usual != null && !masked
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            total.value < usual.value
                                ? l10n.todayLess(
                                    askMoney(
                                      context,
                                      Paise(usual.value - total.value),
                                    ),
                                  )
                                : total.value > usual.value
                                ? l10n.todayMore(
                                    askMoney(
                                      context,
                                      Paise(total.value - usual.value),
                                    ),
                                  )
                                : l10n.todaySameAsUsual,
                            style: soft,
                          ),
                          const SizedBox(height: Space.s8),
                          ExcludeSemantics(
                            child: Column(
                              children: [
                                bar(l10n.todayBar, total.value),
                                bar(l10n.todayUsualBar, usual.value),
                              ],
                            ),
                          ),
                        ],
                      )
                    : null,
              ),
            ],
          );
        },
      ),
    );
  }
}
