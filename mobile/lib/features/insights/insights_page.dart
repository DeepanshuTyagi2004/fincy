import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/catch_up.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/refresh_actions.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/list_row.dart';
import '../../widgets/month_wave.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../linked/link_suggestion_card.dart';
import '../transaction/entry_display.dart';
import 'breakdown.dart';
import 'category_rows.dart';
import 'compare_periods.dart';
import 'entry_tiles.dart';
import 'insights_providers.dart';
import 'top_spends.dart';
import '../../widgets/silk_panel.dart';

enum _InsightTab { spent, received }

/// The Insights tab (mono insights): what was spent this month as one figure
/// and a wave of its payments, the pages to look closer on and where it went;
/// or what came in and what is still with you.
class InsightsPage extends ConsumerStatefulWidget {
  const InsightsPage({super.key});

  @override
  ConsumerState<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends ConsumerState<InsightsPage> {
  _InsightTab _tab = _InsightTab.spent;

  /// The day picked on the month wave, with its month: a day number alone
  /// would carry into the next month.
  ({YearMonth month, int day})? _day;

  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.screen),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final ist = istNow(now);
    final ledger = ref.watch(ledgerProvider);
    void openMonth() => context.push(Routes.calendarOf(ist.year, ist.month));

    return FincyRefresh(
      onRefresh: () => ref.read(catchUpProvider).pull(),
      onHardRefresh: () => hardRefreshWithNote(context, ref),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          bottom: FincyContentInset.of(context) + Space.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Entrance(
              index: 0,
              child: FincyScreenHeader(
                root: true,
                title: l10n.tabInsights,
                action: FincyIconButton(
                  icon: Icons.calendar_today_outlined,
                  label: l10n.insightsOpenCalendar,
                  onPressed: openMonth,
                ),
              ),
            ),
            _inset(
              Entrance(
                index: 1,
                child: FincySegmented(
                  keyPrefix: 'insight-tab',
                  labels: [l10n.insightsTabSpent, l10n.insightsTabReceived],
                  selected: _tab.index,
                  onChanged: (i) =>
                      setState(() => _tab = _InsightTab.values[i]),
                ),
              ),
            ),
            const SizedBox(height: Space.s24),
            Entrance(
              index: 2,
              child: Morph(
                child: ledger.whenKept(
                  loading: () => KeyedSubtree(
                    key: const ValueKey('loading'),
                    child: SizedBox(
                      height: Sizes.emptyCardHeight,
                      child: LoadingState(message: l10n.insightsLoading),
                    ),
                  ),
                  // Tall enough for the poster.
                  error: (_, _) => KeyedSubtree(
                    key: const ValueKey('error'),
                    child: SizedBox(
                      height: FrameTokens.posterRoom,
                      child: ErrorState(
                        title: l10n.insightsPageErrorTitle,
                        message: l10n.insightsPageErrorMessage,
                        actionLabel: l10n.homeErrorRetry,
                        onAction: () => ref
                          ..invalidate(ledgerProvider)
                          ..invalidate(monthSummaryProvider),
                      ),
                    ),
                  ),
                  data: (entries) => KeyedSubtree(
                    // A new key for the first read and each tab: they fade over.
                    key: ValueKey(ref.watch(firstReadProvider) ? null : _tab),
                    child: _month(entries),
                  ),
                ),
              ),
            ),
            // Free for everyone (#66); independent of the ledger totals above.
            const SizedBox(height: Space.s24),
            _inset(const Entrance(index: 6, child: _AlsoRows())),
          ],
        ),
      ),
    );
  }

  /// Everything that needs the ledger. No figure shows until it is settled
  /// (#95).
  Widget _month(List<LedgerEntry> entries) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final now = ref.watch(nowProvider);
    final ist = istNow(now);
    final received = _tab == _InsightTab.received;
    const reading = FincyCard(
      child: SizedBox(height: Sizes.emptyCardHeight, child: ReadingState()),
    );
    if (ref.watch(firstReadProvider)) return _inset(reading);

    final summary = ref.watch(monthSummaryProvider(istYearMonth(now)));
    final slices = breakdown(
      entries,
      year: ist.year,
      month: ist.month,
      spent: !received,
      nowUtc: now,
    );
    // The month the rows sum, spend only (#106).
    final range = (
      fromUtc: istMonthStartUtc(now),
      toUtc: istMonthStartUtc(now, monthsBack: -1),
    );
    final empty = FincyCard(
      child: SizedBox(
        height: Sizes.emptyCardHeight,
        child: EmptyState(
          icon: Icons.donut_large_rounded,
          title: l10n.insightsCategoriesTitle,
          message: received
              ? l10n.insightsCategoriesReceivedMessage
              : l10n.insightsCategoriesMessage,
        ),
      ),
    );

    final totals = Morph(
      child: summary.whenKept(
        loading: () => KeyedSubtree(
          key: const ValueKey('loading'),
          child: SizedBox(
            height: Sizes.emptyCardHeight,
            child: LoadingState(message: l10n.insightsLoading),
          ),
        ),
        error: (_, _) => KeyedSubtree(
          key: const ValueKey('error'),
          child: FincyCard(
            child: ErrorState(
              title: l10n.insightsErrorTitle,
              message: l10n.insightsErrorMessage,
              actionLabel: l10n.homeErrorRetry,
              onAction: () => ref.invalidate(monthSummaryProvider),
            ),
          ),
        ),
        data: (s) => KeyedSubtree(
          key: ValueKey(!s.settled),
          child: !s.settled
              ? reading
              : received
              ? _StillWithYou(summary: s, month: monthName(ist.month, locale))
              : _Spent(total: s.spend, month: monthName(ist.month, locale)),
        ),
      ),
    );

    if (received) {
      return _inset(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            totals,
            const SizedBox(height: Space.s24),
            Morph(
              child: KeyedSubtree(
                key: ValueKey(slices.isEmpty),
                child: slices.isEmpty
                    ? empty
                    : _CameIn(
                        slices: slices,
                        entries: entries,
                        total: summary.value?.income,
                      ),
              ),
            ),
            const SizedBox(height: Space.s24),
            _WentOut(
              spent: summary.value?.spend,
              onByCategory: () => setState(() => _tab = _InsightTab.spent),
            ),
          ],
        ),
      );
    }

    final lastMonth = DateTime.utc(ist.year, ist.month - 1).month;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _inset(totals),
        const SizedBox(height: Space.s16),
        _wave(entries),
        const SizedBox(height: Space.s32),
        _inset(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: l10n.insightsWhereItWent,
                actionLabel: l10n.insightsCompareTile,
                onAction: () => context.push(Routes.insightsCompare),
              ),
              Morph(
                child: KeyedSubtree(
                  key: ValueKey(slices.isEmpty),
                  child: slices.isEmpty
                      ? empty
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CategoryRows(
                              slices: slices,
                              lastMonth: monthShort(lastMonth, locale),
                              onOpen: (slice) => context.push(
                                Routes.insightsCategoryOf(
                                  slice.isOther ? '' : slice.key,
                                ),
                              ),
                            ),
                            const SizedBox(height: Space.s8),
                            FincyButton(
                              key: const ValueKey('insights-all-payments'),
                              label: l10n.insightsAllPayments,
                              kind: FincyButtonKind.secondary,
                              onPressed: () =>
                                  context.push(periodListRoute(range)),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: Space.s32),
              const SpendInsights(),
              // Directly below Top spends (owner feedback, #112).
              const LinkSuggestionSection(
                padding: EdgeInsets.only(top: Space.s16),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.s32),
        _inset(SectionHeader(title: l10n.insightsLookCloser)),
        const SizedBox(height: Space.s8),
        _inset(const EntryTiles()),
      ],
    );
  }

  /// The month so far as one line per payment; a picked day says what it came
  /// to and opens its payments.
  Widget _wave(List<LedgerEntry> entries) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final ist = istNow(ref.watch(nowProvider));
    final days = DateTime.utc(ist.year, ist.month + 1, 0).day;
    final byDay = <int, int>{};
    final payments = <WavePayment>[];
    for (final e in entries) {
      if (e.ledgerClass != LedgerClass.spend) continue;
      final at = istNow(e.occurredAt);
      if (at.year != ist.year || at.month != ist.month) continue;
      payments.add(
        WavePayment(
          day: at.day,
          paise: e.amount.value,
          pigment: Pigments.of(e.category),
        ),
      );
      byDay[at.day] = (byDay[at.day] ?? 0) + e.amount.value;
    }
    payments.sort((a, b) => a.day.compareTo(b.day));
    final month = monthName(ist.month, locale);
    String says(int day) => l10n.insightsWaveDay(
      '$day $month',
      formatRupees(Paise(byDay[day] ?? 0), paise: false),
    );
    final YearMonth shown = (year: ist.year, month: ist.month);
    final picked = _day?.month == shown ? _day!.day : null;

    Widget tick(int day, String label, {bool strong = false}) => Align(
      alignment: Alignment(days <= 1 ? 0 : (day - 1) / (days - 1) * 2 - 1, 0),
      child: Text(
        label,
        style: FincyType.s.copyWith(
          color: strong ? colors.text : colors.soft,
          fontWeight: strong ? FontWeight.w600 : null,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonthWave(
          days: days,
          today: ist.day,
          payments: payments,
          picked: picked,
          onPicked: (day) => setState(() => _day = (month: shown, day: day)),
          semanticsLabel: l10n.insightsWaveLabel(month),
          dayLabel: says,
        ),
        _inset(
          ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, box) {
                // Where [tick] puts a label of [width] for [day].
                (double, double) span(int day, double width) {
                  final left = days <= 1
                      ? (box.maxWidth - width) / 2
                      : (box.maxWidth - width) * (day - 1) / (days - 1);
                  return (left, left + width);
                }

                final today = span(
                  ist.day,
                  waveLabelWidth(context, l10n.insightsWaveToday, strong: true),
                );
                // A day gives way to today when they would touch.
                bool clear(int day) {
                  final (left, right) = span(
                    day,
                    waveLabelWidth(context, '$day'),
                  );
                  return (day - ist.day).abs() > InsightsTokens.waveTickClear &&
                      (right + Space.s4 <= today.$1 ||
                          left >= today.$2 + Space.s4);
                }

                return Stack(
                  children: [
                    for (final day in [
                      // Every week, and always the last day.
                      for (
                        var day = 1;
                        day < days - InsightsTokens.waveTickClear;
                        day += InsightsTokens.waveTickStep
                      )
                        day,
                      days,
                    ])
                      if (clear(day)) tick(day, '$day'),
                    tick(ist.day, l10n.insightsWaveToday, strong: true),
                  ],
                );
              },
            ),
          ),
        ),
        Reveal(
          child: picked == null
              ? null
              : _inset(
                  ListRow(
                    key: const ValueKey('insights-wave-day'),
                    title: says(picked),
                    subtitle: l10n.insightsWaveDaySee,
                    chevron: true,
                    onTap: () => context.push(
                      Routes.transactionsFiltered(
                        from: DateTime.utc(ist.year, ist.month, picked),
                        to: DateTime.utc(ist.year, ist.month, picked),
                        spentOnly: true,
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// This month's spending as one figure, which opens its calendar (#106), with
/// the line against last month under it.
class _Spent extends ConsumerWidget {
  const _Spent({required this.total, required this.month});

  final Paise total;
  final String month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final ist = istNow(ref.watch(nowProvider));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.heroSpentLabel(month),
          style: FincyType.body.copyWith(color: colors.soft),
        ),
        Semantics(
          button: true,
          hint: l10n.chartOpensCalendar,
          child: InkWell(
            key: const ValueKey('insights-total'),
            onTap: () => context.push(Routes.calendarOf(ist.year, ist.month)),
            child: AmountText(
              total,
              // Whole rupees on this page; the exact total is one tap away.
              paise: false,
              size: AmountSize.lead,
              alignment: AlignmentDirectional.centerStart,
            ),
          ),
        ),
        const PaceLine(),
      ],
    );
  }
}

/// What this month's money in is still worth after its spending, on brass.
class _StillWithYou extends StatelessWidget {
  const _StillWithYou({required this.summary, required this.month});

  final MonthSummary summary;
  final String month;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final income = summary.income.value;
    final left = income - summary.spend.value;
    // A shortfall is spending over income, never a minus "kept".
    final over = left < 0;
    return SilkPanel(
      child: Builder(
        builder: (context) {
          final colors = context.fincyColors;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                over ? l10n.insightsOverIncome : l10n.insightsStillWithYou,
                style: FincyType.body.copyWith(
                  color: colors.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: Space.s48),
              AmountText(
                Paise(left.abs()),
                // Whole rupees, as on the Spent tab.
                paise: false,
                size: AmountSize.hero,
                alignment: AlignmentDirectional.centerStart,
              ),
              const SizedBox(height: Space.s12),
              Text(
                income == 0 || over
                    ? l10n.insightsOverIncomeBody(
                        formatRupees(summary.income),
                        month,
                      )
                    : l10n.insightsKept(
                        (left * InsightsTokens.percentMax / income).round(),
                        formatRupees(summary.income),
                        month,
                      ),
                style: FincyType.p.copyWith(color: colors.text),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Who the money came from, one row per payer.
class _CameIn extends ConsumerWidget {
  const _CameIn({
    required this.slices,
    required this.entries,
    required this.total,
  });

  final List<Slice> slices;
  final List<LedgerEntry> entries;
  final Paise? total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final ist = istNow(now);
    final from = istMonthStartUtc(now);
    final to = istMonthStartUtc(now, monthsBack: -1);
    final total = this.total;
    int count(Slice slice) => entries
        .where(
          (e) =>
              e.ledgerClass == LedgerClass.income &&
              !e.occurredAt.isBefore(from) &&
              e.occurredAt.isBefore(to) &&
              slice.payers.contains(e.payee ?? ''),
        )
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l10n.insightsCameIn,
          total: total == null ? null : formatRupees(total),
          actionLabel: l10n.insightsViewAll,
          // The calendar shows spending only, so money received opens its list.
          onAction: () => context.push(
            Routes.transactionsFiltered(
              from: DateTime.utc(ist.year, ist.month),
              to: DateTime.utc(ist.year, ist.month + 1, 0),
              receivedOnly: true,
            ),
          ),
        ),
        for (final slice in slices)
          ListRow(
            key: ValueKey('source-${slice.isOther ? 'other' : slice.key}'),
            leading: ExcludeSemantics(
              child: slice.isOther
                  ? const FincyAppTile.icon(Icons.more_horiz_rounded)
                  : FincyAppTile.face(slice.key),
            ),
            title: slice.isOther ? l10n.insightsOtherSources : slice.key,
            subtitle: l10n.insightsSourceCount(count(slice)),
            trailing: AmountText(slice.amount, sign: AmountSign.income),
            onTap: () => context.push(
              periodListRoute((fromUtc: from, toUtc: to), payers: slice.payers),
            ),
          ),
      ],
    );
  }
}

/// The other side of the month: what was spent, and what could be kept.
class _WentOut extends ConsumerWidget {
  const _WentOut({required this.spent, required this.onByCategory});

  final Paise? spent;
  final VoidCallback onByCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ist = istNow(ref.watch(nowProvider));
    final save = ref.watch(savingsReportProvider).value;
    final spent = this.spent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l10n.insightsWentOut,
          actionLabel: l10n.insightsByCategory,
          onAction: onByCategory,
        ),
        if (spent != null)
          ListRow(
            key: const ValueKey('insights-spent-row'),
            title: l10n.insightsSpentRow,
            trailing: AmountText(spent),
            chevron: true,
            onTap: () => context.push(Routes.calendarOf(ist.year, ist.month)),
          ),
        Reveal(
          loading: save == null,
          child: save != null && save.settled && save.tips.isNotEmpty
              ? ListRow(
                  key: const ValueKey('insights-save-row'),
                  title: l10n.insightsSaveEyebrow,
                  subtitle: l10n.insightsSaveMonthly(
                    formatRupees(save.totalMonthly),
                  ),
                  chevron: true,
                  onTap: () => context.push(Routes.saveMore),
                )
              : null,
        ),
      ],
    );
  }
}

/// The pages beside the month: patterns, the year and milestones.
class _AlsoRows extends ConsumerWidget {
  const _AlsoRows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final waiting = ref
        .watch(patternsProvider)
        .value
        ?.where((p) => p.status == PatternStatus.suggested)
        .length;
    Widget row(
      String key,
      IconData icon,
      String title,
      String subtitle,
      String route,
    ) => ListRow(
      key: ValueKey(key),
      icon: icon,
      title: title,
      subtitle: subtitle,
      chevron: true,
      onTap: () => context.push(route),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.insightsAlso),
        row(
          'also-patterns',
          Icons.auto_awesome_outlined,
          l10n.insightsPatternsRow,
          waiting != null && waiting > 0
              ? l10n.insightsPatternsNeedOk(waiting)
              : l10n.insightsPatternsSub,
          Routes.insightsPatterns,
        ),
        row(
          'also-year',
          Icons.calendar_month_outlined,
          l10n.yearTitle,
          l10n.insightsYearSub,
          Routes.year,
        ),
        row(
          'also-milestones',
          Icons.flag_outlined,
          l10n.milestonesTitle,
          l10n.insightsMilestonesSub,
          Routes.milestones,
        ),
      ],
    );
  }
}
