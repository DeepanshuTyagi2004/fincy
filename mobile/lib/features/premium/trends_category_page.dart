import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../insights/compare_periods.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/drag_line_chart.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/morph.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../insights/category_page.dart' show CategoryPayments;
import 'premium_previews.dart';
import 'trends_data.dart';

/// One category over the months of Trends (Premium): its spending on a line
/// to drag along, set against a usual month, then the chosen month's places
/// and payments.
class TrendsCategoryPage extends ConsumerStatefulWidget {
  const TrendsCategoryPage({super.key, required this.category, this.month});

  final String category;

  /// The month to start on, as `year * 12 + month`; null for the current one.
  final int? month;

  @override
  ConsumerState<TrendsCategoryPage> createState() => _TrendsCategoryPageState();
}

class _TrendsCategoryPageState extends ConsumerState<TrendsCategoryPage> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final premium = ref.watch(entitlementProvider).premium;
    return FincyScaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: FincyContentInset.of(context) + Space.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FincyScreenHeader(title: categoryLabel(l10n, widget.category)),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.screen,
                vertical: Space.s8,
              ),
              child: premium
                  ? Morph(child: _body(l10n))
                  : LockedCard(
                      title: l10n.trendsLockedTitle,
                      benefit: l10n.trendsLockedBenefit,
                      onUnlock: () => context.push(Routes.paywall),
                      preview: const TrendsLockPreview(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(AppLocalizations l10n) {
    if (ref.watch(firstReadProvider)) {
      return const SizedBox(
        key: ValueKey('reading'),
        height: Sizes.emptyCardHeight,
        child: ReadingState(),
      );
    }
    final totals = ref.watch(trendsProvider);
    final history = ref.watch(trendsCategoriesProvider);
    final ledger = ref.watch(ledgerProvider);
    if (totals.hasError || history.hasError || ledger.hasError) {
      return ErrorState(
        key: const ValueKey('error'),
        title: l10n.trendsErrorTitle,
        message: l10n.trendsErrorMessage,
        actionLabel: l10n.homeErrorRetry,
        onAction: () => ref
          ..invalidate(trendsProvider)
          ..invalidate(trendsCategoriesProvider)
          ..invalidate(ledgerProvider),
      );
    }
    final all = totals.value;
    final spends = history.value;
    final entries = ledger.value;
    if (all == null || spends == null || entries == null) {
      return SizedBox(
        key: const ValueKey('loading'),
        height: Sizes.emptyCardHeight,
        child: LoadingState(message: l10n.trendsLoading),
      );
    }
    // The same months as Trends: from the first with any money in or out.
    final first = all.indexWhere(
      (m) => m.spend.value != 0 || m.income.value != 0,
    );
    if (first < 0 || spends.every((m) => m[widget.category] == null)) {
      return EmptyState(
        key: const ValueKey('empty'),
        title: l10n.categoryPageEmptyTitle,
        message: l10n.trendsEmptyMessage,
      );
    }
    // Usual as Trends counts it, over the same finished months.
    final usual = usualMonth([
      for (var i = 0; i < all.length - 1; i++)
        (
          year: all[i].year,
          month: all[i].month,
          spend: spends[i][widget.category]?.value ?? 0,
        ),
    ], firstPaymentAt(entries));
    return _data(
      l10n,
      all.sublist(first),
      spends.sublist(first),
      entries,
      usual,
    );
  }

  Widget _data(
    AppLocalizations l10n,
    List<MonthTotals> months,
    List<Map<String, Paise>> history,
    List<LedgerEntry> entries,
    int? usual,
  ) {
    final locale = Localizations.localeOf(context).toString();
    Paise spent(int i) => history[i][widget.category] ?? const Paise(0);
    final last = months.length - 1;
    final start = months.indexWhere(
      (m) => m.year * 12 + m.month == widget.month,
    );
    final at = math.min(_picked ?? (start < 0 ? last : start), last);
    final month = months[at];
    final name = monthName(month.month, locale);
    final diff = usual == null ? 0 : spent(at).value - usual;
    final range = (
      fromUtc: istDayStartUtc(month.year, month.month, 1),
      toUtc: istDayStartUtc(month.year, month.month + 1, 1),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CoverCard(
          pigment: Pigments.of(widget.category),
          child: Builder(
            builder: (context) {
              final colors = context.fincyColors;
              final ink = FincyType.body.copyWith(color: colors.text);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    at == last
                        ? l10n.trendsSpentSoFar(name)
                        : l10n.trendsSpentIn(name),
                    style: ink,
                  ),
                  const SizedBox(height: Space.s12),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AmountText(
                      spent(at),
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
                      initial: at,
                      limit: usual != null && usual > 0
                          ? ChartLimit(value: usual, label: '')
                          : null,
                      points: [
                        for (final (i, m) in months.indexed)
                          ChartPoint(
                            label: monthName(m.month, locale),
                            value: spent(i).value,
                            amount: formatRupees(spent(i)),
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
              Paise(
                [
                  for (var i = 0; i <= last; i++) spent(i).value,
                ].reduce((a, b) => a + b),
              ),
            ),
          ),
          key: const ValueKey('trends-category-total'),
          style: FincyType.s.copyWith(color: context.fincyColors.soft),
        ),
        Morph(
          child: KeyedSubtree(
            key: ValueKey(spent(at).value == 0),
            child: spent(at).value == 0
                ? Padding(
                    padding: const EdgeInsets.only(top: Space.s24),
                    child: Text(
                      l10n.trendsCategoryNone(name),
                      key: const ValueKey('trends-category-none'),
                      style: FincyType.body.copyWith(
                        color: context.fincyColors.soft,
                      ),
                    ),
                  )
                : CategoryPayments(
                    entries: entries,
                    categories: {widget.category},
                    range: range,
                  ),
          ),
        ),
      ],
    );
  }
}
