import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/catch_up.dart';
import '../../app/refresh_actions.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../premium/premium_gate.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/pill.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'breakdown.dart';
import '../linked/link_suggestion_card.dart';
import 'category_breakdown.dart';
import 'compare_periods.dart';
import 'entry_tiles.dart';
import 'patterns_section.dart';
import 'top_spends.dart';
import '../../widgets/fincy_segmented.dart';

enum _InsightTab { overview, spent, received }

/// The Insights tab: the month's real totals as dot digits under Overview,
/// Spent and Received tabs, over dot pies of where the month's money went
/// (spending by category, income by payer) from the ledger.
class InsightsPage extends ConsumerStatefulWidget {
  const InsightsPage({super.key});

  @override
  ConsumerState<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends ConsumerState<InsightsPage> {
  _InsightTab _tab = _InsightTab.spent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final now = ref.watch(nowProvider);
    final ist = istNow(now);
    void openMonth() => context.push(Routes.calendarOf(ist.year, ist.month));
    // The calendar shows spending only, so money received opens its list.
    void openReceived() => context.push(
      Routes.transactionsFiltered(
        from: DateTime.utc(ist.year, ist.month),
        to: DateTime.utc(ist.year, ist.month + 1, 0),
        receivedOnly: true,
      ),
    );
    final month = monthName(ist.month, locale);
    // DateTime rolls month 0 back to December.
    final lastMonth = DateTime.utc(ist.year, ist.month - 1).month;
    final summary = ref.watch(monthSummaryProvider(istYearMonth(now)));

    final received = _tab == _InsightTab.received;
    final cardTitle = received
        ? l10n.heroReceivedLabel(month)
        : l10n.heroSpentLabel(month);
    final ledger = ref.watch(ledgerProvider);
    // Every figure and slice is a total: none shows until the ledger is
    // settled (#95).
    final settled = !ref.watch(firstReadProvider);

    return FincyRefresh(
      onRefresh: () => ref.read(catchUpProvider).pull(),
      onHardRefresh: () => hardRefreshWithNote(context, ref),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          Space.screen,
          Space.s16,
          Space.screen,
          FincyContentInset.of(context) + Space.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Entrance(
              index: 0,
              // The month pill ends flush right; it gets at most its share of
              // the row (wrapping at large text) and the title the rest.
              child: LayoutBuilder(
                builder: (context, box) => Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.tabInsights,
                          style: text.headlineLarge,
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                      ),
                      child: FincyPill(
                        label: monthYear(ist, locale),
                        icon: Icons.calendar_today_outlined,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.s16),
            Entrance(
              index: 1,
              child: FincySegmented(
                keyPrefix: 'insight-tab',
                labels: [
                  l10n.insightsTabOverview,
                  l10n.insightsTabSpent,
                  l10n.insightsTabReceived,
                ],
                selected: _tab.index,
                onChanged: (i) => setState(() => _tab = _InsightTab.values[i]),
              ),
            ),
            const SizedBox(height: Space.s16),
            Entrance(
              index: 2,
              child: ledger.whenKept(
                loading: () => SizedBox(
                  height: Sizes.emptyCardHeight,
                  child: LoadingState(message: l10n.insightsLoading),
                ),
                // In a card like the empty state, so the page keeps its shape.
                error: (_, _) => FincyCard(
                  child: ErrorState(
                    title: l10n.insightsErrorTitle,
                    message: l10n.insightsErrorMessage,
                    actionLabel: l10n.homeErrorRetry,
                    onAction: () {
                      ref
                        ..invalidate(ledgerProvider)
                        ..invalidate(monthSummaryProvider);
                    },
                  ),
                ),
                data: (entries) {
                  if (!settled) return const _Reading();
                  final slices = breakdown(
                    entries,
                    year: ist.year,
                    month: ist.month,
                    spent: !received,
                    nowUtc: now,
                  );
                  if (slices.isEmpty) {
                    return FincyCard(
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
                  }
                  // The month the pies sum, spend only (#106).
                  void open(Slice slice, {String? sub}) => context.push(
                    periodListRoute(
                      (
                        fromUtc: istMonthStartUtc(now),
                        toUtc: istMonthStartUtc(now, monthsBack: -1),
                      ),
                      sub: sub,
                      insight: received
                          ? null
                          : InsightFilters(categories: slice.categories),
                      payers: received ? slice.payers : null,
                    ),
                  );
                  // Keyed by tab, so a new set of pies starts on its largest.
                  return CategoryBreakdown(
                    key: ValueKey(received),
                    title: cardTitle,
                    slices: slices,
                    spent: !received,
                    month: month,
                    lastMonth: monthName(lastMonth, locale),
                    lastMonthShort: monthShort(lastMonth, locale),
                    onSeePayments: open,
                    onSeeSubcategory: (slice, sub) => open(slice, sub: sub),
                  );
                },
              ),
            ),
            // The ledger failing fails the totals too: one error and one retry
            // above, not the same message twice.
            if (!ledger.hasError) ...[
              const SizedBox(height: Space.s24),
              Entrance(
                index: 3,
                // Trends is Premium (#70): Free taps through to the paywall.
                // It charts spending only, so Received opens its payments.
                child: SectionHeader(
                  title: switch (_tab) {
                    _InsightTab.overview => l10n.insightsMonthOverviewTitle,
                    _InsightTab.spent => l10n.insightsOverviewTitle,
                    _InsightTab.received => l10n.insightsReceivedTitle,
                  },
                  actionLabel: l10n.insightsViewAll,
                  onAction: received
                      ? openReceived
                      : () => PremiumGate.run(
                          context,
                          ref,
                          () => context.push(Routes.trends),
                        ),
                ),
              ),
              const SizedBox(height: Space.s16),
              Entrance(
                index: 4,
                child: !settled
                    ? const _Reading()
                    : summary.whenKept(
                        loading: () => SizedBox(
                          height: Sizes.emptyCardHeight,
                          child: LoadingState(message: l10n.insightsLoading),
                        ),
                        error: (_, _) => FincyCard(
                          child: ErrorState(
                            title: l10n.insightsErrorTitle,
                            message: l10n.insightsErrorMessage,
                            actionLabel: l10n.homeErrorRetry,
                            onAction: () =>
                                ref.invalidate(monthSummaryProvider),
                          ),
                        ),
                        data: (s) => !s.settled
                            ? const _Reading()
                            : _tab == _InsightTab.overview
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _Total(
                                      caption: l10n.insightsTabSpent,
                                      amount: s.spend,
                                      onTap: openMonth,
                                    ),
                                  ),
                                  const SizedBox(width: Space.s16),
                                  Expanded(
                                    child: _Total(
                                      caption: l10n.insightsTabReceived,
                                      amount: s.income,
                                      onTap: openReceived,
                                      opensList: true,
                                    ),
                                  ),
                                ],
                              )
                            : _Total(
                                amount: _tab == _InsightTab.spent
                                    ? s.spend
                                    : s.income,
                                onTap: received ? openReceived : openMonth,
                                opensList: received,
                              ),
                      ),
              ),
              // Pace and top spends are about spending, so not on Received.
              if (_tab != _InsightTab.received) ...[
                const SizedBox(height: Space.s16),
                const Entrance(index: 5, child: SpendInsights()),
              ],
              // Directly below Top spends (owner feedback, #112).
              const LinkSuggestionSection(
                padding: EdgeInsets.only(top: Space.s16),
              ),
              const SizedBox(height: Space.s24),
              const Entrance(index: 6, child: EntryTiles()),
            ],
            // Free for everyone (#66); independent of the ledger totals above.
            const SizedBox(height: Space.s24),
            const Entrance(index: 7, child: PatternsSection()),
          ],
        ),
      ),
    );
  }
}

/// Stands in for a total or the breakdown while the ledger is being read.
class _Reading extends StatelessWidget {
  const _Reading();

  @override
  Widget build(BuildContext context) => const FincyCard(
    child: SizedBox(height: Sizes.emptyCardHeight, child: ReadingState()),
  );
}

/// An amount as a Geist ₹ and dot digits, scaled down to fit. The exact
/// amount, paise included, is the spoken value.
class _Total extends StatelessWidget {
  const _Total({
    required this.amount,
    required this.onTap,
    this.opensList = false,
    this.caption,
  });

  final Paise amount;

  /// Opens this month's calendar (#106), or with [opensList] the payments.
  final VoidCallback onTap;
  final bool opensList;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final digits = formatRupees(amount).replaceFirst('₹', '');
    final exact = formatRupees(amount, paise: true).replaceFirst('₹', '');
    final caption = this.caption;

    return Semantics(
      container: true,
      label: caption,
      value: l10n.amountLabel(exact),
      excludeSemantics: true,
      button: true,
      hint: opensList ? l10n.chartOpensPayments : l10n.chartOpensCalendar,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (caption != null) ...[
              Text(
                caption,
                style: text.bodySmall!.copyWith(color: colors.text2),
              ),
              const SizedBox(height: Space.s8),
            ],
            Row(
              children: [
                Text(
                  '₹',
                  style: text.displaySmall!.copyWith(color: colors.text2),
                ),
                const SizedBox(width: Space.s12),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: DotMatrix.digits(digits),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
