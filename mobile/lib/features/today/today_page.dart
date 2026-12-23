import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/silk.dart';
import '../../widgets/states.dart';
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

  Future<void> _change(TodayPayment p) async {
    final choice = await pickCategory(context, p.question);
    if (choice == null || !mounted) return;
    await _answer(p, choice.category, always: choice.always);
  }

  /// Marks every sorted payment handled, with one Undo for all of them.
  Future<void> _looksRight(List<TodayPayment> sorted) async {
    final engine = ref.read(engineProvider);
    final overlay = Overlay.of(context, rootOverlay: true);
    final l10n = AppLocalizations.of(context);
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
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget frame(Widget body) => FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.transactionsToday),
          Expanded(child: body),
        ],
      ),
    );
    final loading = LoadingState(message: l10n.homeLoading);
    // The first read's empty list must not read as "all caught up".
    if (ref.watch(firstReadProvider)) return frame(loading);
    return frame(
      ref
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
    return ListView(
      padding: padding,
      children: [
        _DayCard(now: now, total: total, usual: usual),
        for (final p in unsorted) _row(context, p, now),
        const SizedBox(height: Space.s24),
        SectionHeader(title: l10n.askPayments(today.length)),
        for (final e in today)
          TransactionRow(
            key: ValueKey('today-${e.id}'),
            entry: e,
            now: now,
            linkedCount: linked[e.groupId],
          ),
        if (sorted.isNotEmpty) ...[
          const SizedBox(height: Space.s24),
          FincyButton(
            key: const ValueKey('today-looks-right'),
            label: l10n.todayLooksRight,
            onPressed: () => unawaited(_looksRight(sorted)),
          ),
        ],
      ],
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
            onPressed: () => unawaited(_change(p)),
          ),
        ] else
          (
            key: ValueKey('pick-$id'),
            label: l10n.justPaidPick,
            onPressed: () => unawaited(_change(p)),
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
        child: Text(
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
      if (today.isNotEmpty) ...[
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
          line(
            e.payeeLabelText(l10n),
            // Money in is marked: it is not part of the total.
            e.direction == Direction.credit
                ? '+${formatRupees(e.amount)}'
                : formatRupees(e.amount),
          ),
        Divider(color: colors.line),
        line(l10n.todayTotal, formatRupees(total), strong: true),
        if (usual != null) line(l10n.todayUsualDay, formatRupees(usual)),
      ],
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: ColoredBox(
        color: context.fincyColors.ask,
        child: Silk(
          pigment: Pigments.of('shopping'),
          flow: SilkFlow.ribbon,
          child: Padding(
            padding: const EdgeInsets.all(Space.screen),
            child: OnAskCard(
              child: Builder(
                builder: (context) {
                  final colors = context.fincyColors;
                  final soft = FincyType.s.copyWith(color: colors.soft);
                  final most = usual != null && usual.value > total.value
                      ? usual.value
                      : total.value;
                  Widget bar(String name, int paise) => Padding(
                    padding: const EdgeInsets.only(top: Space.s8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: MediaQuery.textScalerOf(
                            context,
                          ).scale(Space.s48),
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
                          formatRupees(total),
                          key: const ValueKey('today-total'),
                          style: FincyType.n74.copyWith(color: colors.text),
                        ),
                      ),
                      if (usual != null) ...[
                        Text(
                          total.value < usual.value
                              ? l10n.todayLess(
                                  formatRupees(
                                    Paise(usual.value - total.value),
                                  ),
                                )
                              : total.value > usual.value
                              ? l10n.todayMore(
                                  formatRupees(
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
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
