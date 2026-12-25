import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/async_keep.dart';
import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/theme/premium_tokens.dart';
import '../../app/providers.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../insights/compare_periods.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/drag_line_chart.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../profile/profile_frame.dart' show RowGroup;
import '../sorting/uncategorised_line.dart';
import 'premium_previews.dart';
import 'trends_data.dart';
import '../../widgets/silk_panel.dart';

/// Trends (Premium, decision #66): twelve months of spending on a line to
/// drag along, and the chosen month's cash flow, all from the on-phone engine. A Free
/// user sees a locked card that opens the paywall.
class TrendsPage extends ConsumerWidget {
  const TrendsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final premium = ref.watch(entitlementProvider).premium;
    // The header and the line stay put; the rest scrolls under them.
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.trendsTitle),
          // Premium only, and not before the ledger is read (#95).
          if (premium && !ref.watch(firstReadProvider))
            UncategorisedLine(period: trendsRange(ref.watch(nowProvider))),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: Space.screen,
                right: Space.screen,
                bottom: FincyContentInset.of(context) + Space.s16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: Space.s8),
                  if (premium)
                    const _TrendsBody()
                  else ...[
                    LockedCard(
                      title: l10n.trendsLockedTitle,
                      benefit: l10n.trendsLockedBenefit,
                      onUnlock: () => context.push(Routes.paywall),
                      preview: const TrendsLockPreview(),
                      compare: (
                        l10n.trendsCompareFree,
                        l10n.trendsComparePremium,
                      ),
                    ),
                    const _StillFree(),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What a Free user keeps, under the lock.
class _StillFree extends ConsumerWidget {
  const _StillFree();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = istDay(ref.watch(nowProvider));
    final last = DateFormat.MMMM(
      Localizations.localeOf(context).toString(),
    ).format(DateTime.utc(now.year, now.month - 1));
    return RowGroup(
      title: l10n.trendsStillFree,
      rows: [
        ListRow(
          title: l10n.trendsFreeMonths,
          subtitle: l10n.trendsFreeMonthsSub,
          chevron: true,
          onTap: () => context.go(Routes.insights),
        ),
        ListRow(
          title: l10n.trendsFreeCompare(last),
          titleMaxLines: null,
          chevron: true,
          onTap: () => context.push(Routes.insightsCompare),
        ),
      ],
    );
  }
}

class _TrendsBody extends ConsumerWidget {
  const _TrendsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Every bar and figure is a total: none during the first read (#95).
    if (ref.watch(firstReadProvider)) {
      return const Morph(
        child: SizedBox(
          key: ValueKey('reading'),
          height: Sizes.emptyCardHeight,
          child: ReadingState(),
        ),
      );
    }
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    return Morph(
      child: ref
          .watch(trendsProvider)
          .whenKept(
            loading: () => KeyedSubtree(
              key: const ValueKey('loading'),
              child: SizedBox(
                height: Sizes.emptyCardHeight,
                child: LoadingState(message: l10n.trendsLoading),
              ),
            ),
            error: (_, _) => KeyedSubtree(
              key: const ValueKey('error'),
              child: SizedBox(
                height: FrameTokens.posterRoom,
                child: ErrorState(
                  title: l10n.trendsErrorTitle,
                  message: l10n.trendsErrorMessage,
                  actionLabel: l10n.homeErrorRetry,
                  onAction: () => ref.invalidate(trendsProvider),
                ),
              ),
            ),
            data: (months) {
              // Months before the first payment are unknown, not ₹0.
              final first = months.indexWhere(
                (m) => m.spend.value != 0 || m.income.value != 0,
              );
              return first < 0
                  ? const _TrendsEmpty()
                  : _TrendsData(
                      months: months.sublist(first),
                      usual: usualMonth([
                        for (final m in months.take(months.length - 1))
                          (year: m.year, month: m.month, spend: m.spend.value),
                      ], firstPaymentAt(ledger)),
                    );
            },
          ),
    );
  }
}

/// The chosen month on colour, its place among the twelve on a line to drag
/// along, and that month's cash flow. It starts on the current month.
class _TrendsData extends StatefulWidget {
  const _TrendsData({required this.months, required this.usual});

  final List<MonthTotals> months;

  /// The spend of a usual month, from [usualMonth].
  final int? usual;

  @override
  State<_TrendsData> createState() => _TrendsDataState();
}

class _TrendsDataState extends State<_TrendsData> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final months = widget.months;
    final at = math.min(_picked ?? months.length - 1, months.length - 1);
    final month = months[at];
    final name = monthName(month.month, locale);
    final usual = widget.usual;
    final diff = usual == null ? 0 : month.spend.value - usual;
    final left = month.income.value - month.spend.value;
    void open() => context.push(Routes.calendarOf(month.year, month.month));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SilkPanel(
          child: Builder(
            builder: (context) {
              final colors = context.fincyColors;
              final ink = FincyType.body.copyWith(color: colors.text);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    at == months.length - 1
                        ? l10n.trendsSpentSoFar(name)
                        : l10n.trendsSpentIn(name),
                    style: ink,
                  ),
                  const SizedBox(height: Space.s12),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AmountText(
                      month.spend,
                      size: AmountSize.large,
                      color: colors.text,
                    ),
                  ),
                  if (usual != null) ...[
                    const SizedBox(height: Space.s8),
                    Text(
                      diff == 0
                          ? l10n.trendsAtUsual
                          : diff < 0
                          ? l10n.trendsBelowUsual(formatRupees(Paise(-diff)))
                          : l10n.trendsAboveUsual(formatRupees(Paise(diff))),
                      style: ink,
                    ),
                  ],
                  // One month is no line.
                  if (months.length > 1) ...[
                    const SizedBox(height: Space.s16),
                    DragLineChart(
                      semanticsLabel: l10n.trendsBarsLabel(months.length),
                      color: colors.text,
                      points: [
                        for (final m in months)
                          ChartPoint(
                            label: monthName(m.month, locale),
                            value: m.spend.value,
                            amount: formatRupees(m.spend),
                          ),
                      ],
                      ticks: {
                        for (final (i, m) in months.indexed)
                          i: monthName(m.month, locale).characters.first,
                      },
                      onPicked: (i) => setState(() => _picked = i),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: Space.s8),
        Text(
          l10n.trendsYearTotal(
            months.length,
            formatRupees(
              months.fold(const Paise(0), (sum, m) => sum + m.spend),
            ),
          ),
          key: const ValueKey('trends-year-total'),
          style: FincyType.s.copyWith(color: context.fincyColors.soft),
        ),
        const SizedBox(height: Space.s12),
        ListRow(
          key: const ValueKey('trends-open-month'),
          title: l10n.trendsOpenMonth(name),
          subtitle: l10n.chartOpensCalendar,
          chevron: true,
          onTap: open,
        ),
        _ByCategory(months: months, at: at),
        const SizedBox(height: Space.s24),
        SectionHeader(title: l10n.trendsCashFlow(name)),
        _cashRow(
          context,
          l10n.trendsMoneyIn,
          AmountText(
            month.income,
            sign: _signOf(month.income, AmountSign.income),
          ),
        ),
        _cashRow(
          context,
          l10n.trendsMoneyOut,
          AmountText(month.spend, sign: _signOf(month.spend, AmountSign.spend)),
        ),
        _cashRow(
          context,
          left < 0 ? l10n.trendsOverspent : l10n.trendsLeftOver,
          // "Overspent" already says which way it went.
          AmountText(
            Paise(left.abs()),
            sign: left > 0 ? AmountSign.income : AmountSign.none,
          ),
        ),
      ],
    );
  }
}

/// A cash flow figure beside its name, under it at large text.
Widget _cashRow(BuildContext context, String title, Widget amount) {
  final stacked = stackButtons(context);
  return ListRow(
    title: title,
    titleMaxLines: InsightsTokens.titleLines,
    trailing: stacked ? null : amount,
    footer: stacked ? amount : null,
  );
}

/// The category history of the last [count] months, the ones on show.
List<Map<String, Paise>>? _historyOf(WidgetRef ref, int count) {
  final all = ref.watch(trendsCategoriesProvider).value;
  if (all == null || all.length < count) return null;
  return all.sublist(all.length - count);
}

/// [sign] for a non-zero [amount]; none for zero, which is neither spent
/// nor received ("₹0", never "−₹0").
AmountSign _signOf(Paise amount, AmountSign sign) =>
    amount.value == 0 ? AmountSign.none : sign;

/// The chosen month's categories, each with its own line over the twelve
/// months and a dashed one for a usual month; a tap opens its own page. Left
/// out until it has loaded.
class _ByCategory extends ConsumerWidget {
  const _ByCategory({required this.months, required this.at});

  final List<MonthTotals> months;
  final int at;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = _historyOf(ref, months.length);
    final picked = [
      if (history != null)
        ...history[at].entries.where((e) => e.value.value > 0),
    ]..sort((a, b) => b.value.value.compareTo(a.value.value));
    return Reveal(
      loading: ref.watch(
        trendsCategoriesProvider.select((c) => c.isLoading && !c.hasValue),
      ),
      child: history == null || picked.isEmpty
          ? null
          : MorphSize(
              child: _categories(
                context,
                history,
                picked,
                firstPaymentAt(ref.watch(ledgerProvider).value ?? const []),
              ),
            ),
    );
  }

  Widget _categories(
    BuildContext context,
    List<Map<String, Paise>> history,
    List<MapEntry<String, Paise>> picked,
    DateTime? firstPayment,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    // The rule of the total's usual, and of the category's own page.
    int usual(String category) =>
        usualMonth([
          for (var i = 0; i < months.length - 1; i++)
            (
              year: months[i].year,
              month: months[i].month,
              spend: history[i][category]?.value ?? 0,
            ),
        ], firstPayment) ??
        0;
    return LayoutBuilder(
      builder: (context, box) {
        final two = MediaQuery.textScalerOf(context).scale(1) <= 1.3;
        final width = two ? (box.maxWidth - Space.s8) / 2 : box.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Space.s24),
            SectionHeader(title: l10n.trendsByCategory),
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                for (final MapEntry(key: category, value: amount) in picked)
                  SizedBox(
                    width: width,
                    child: _CategoryLine(
                      category: category,
                      amount: amount,
                      values: [
                        for (final (i, m) in months.indexed)
                          ChartPoint(
                            label: monthName(m.month, locale),
                            value: history[i][category]?.value ?? 0,
                            amount: formatRupees(
                              history[i][category] ?? const Paise(0),
                            ),
                          ),
                      ],
                      usual: usual(category),
                      at: at,
                      onTap: () => context.push(
                        Routes.trendsCategoryOf(
                          category,
                          year: months[at].year,
                          month: months[at].month,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: Space.s8),
            Text(
              l10n.trendsUsualNote,
              style: FincyType.s.copyWith(color: colors.soft),
            ),
          ],
        );
      },
    );
  }
}

class _CategoryLine extends StatelessWidget {
  const _CategoryLine({
    required this.category,
    required this.amount,
    required this.values,
    required this.usual,
    required this.at,
    required this.onTap,
  });

  final VoidCallback onTap;
  final String category;
  final Paise amount;
  final List<ChartPoint> values;
  final int usual;
  final int at;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final name = categoryLabel(l10n, category);
    final percent = usual <= 0
        ? null
        : ((amount.value - usual) * 100 / usual).round();
    return FincyCard(
      key: ValueKey('trends-category-$category'),
      padding: FincyCard.inset,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: FincyType.body.copyWith(color: colors.text),
                ),
              ),
              ExcludeSemantics(
                child: Icon(Icons.chevron_right_rounded, color: colors.soft),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: AmountText(amount, size: AmountSize.large),
          ),
          if (percent != null)
            Text(
              l10n.trendsOnUsual(
                percent == 0
                    ? '0%'
                    : percent > 0
                    ? '+$percent%'
                    : '\u2212${percent.abs()}%',
              ),
              style: FincyType.s.copyWith(color: colors.soft),
            ),
          // A picture of the months, not a control: the total above is the
          // one to drag.
          IgnorePointer(
            child: DragLineChart(
              key: ValueKey(at),
              semanticsLabel: name,
              color: colors.category(category).dye,
              height: PremiumTokens.trendsSpark,
              limit: usual > 0 ? ChartLimit(value: usual, label: '') : null,
              points: values,
            ),
          ),
        ],
      ),
    );
  }
}

/// No spending or income in the last twelve months: what will fill the
/// screen, in place of empty charts.
class _TrendsEmpty extends StatelessWidget {
  const _TrendsEmpty();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: FrameTokens.posterRoom,
      child: EmptyState(
        icon: Icons.bar_chart_rounded,
        title: l10n.trendsEmptyTitle,
        message: l10n.trendsEmptyMessage,
        flush: true,
      ),
    );
  }
}
