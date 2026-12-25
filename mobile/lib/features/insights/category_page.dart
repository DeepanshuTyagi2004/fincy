import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/async_keep.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/subcategories.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/list_search.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../../widgets/thread_meter.dart';
import '../budgets/budget_providers.dart';
import '../linked/linked_providers.dart';
import '../transaction/entry_display.dart';
import '../transaction/transaction_row.dart';
import '../transaction/txn_tile.dart';
import 'breakdown.dart';
import 'category_rows.dart';
import 'compare_periods.dart';

/// One category of this month (mono category breakdown): the total and its
/// change, its budget, the places the money went and the latest payments.
class CategoryPage extends ConsumerWidget {
  const CategoryPage({super.key, required this.sliceKey});

  /// The slice's category, or '' for the smaller ones gathered as "other".
  final String sliceKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final ist = istNow(now);
    final ledger = ref.watch(ledgerProvider);
    final slice =
        breakdown(
              ledger.value ?? const [],
              year: ist.year,
              month: ist.month,
              spent: true,
              nowUtc: now,
            )
            .where((s) => sliceKey.isEmpty ? s.isOther : s.key == sliceKey)
            .firstOrNull;
    final title = slice == null
        // Nothing this month: the category is still the page's subject.
        ? (sliceKey.isEmpty
              ? l10n.categoryOther
              : categoryLabel(l10n, sliceKey))
        : sliceLabel(l10n, slice);
    Widget fill(Widget state) => SliverFillRemaining(child: state);
    return FincyScaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: FincyScreenHeader(title: title)),
          ...ledger.whenKept(
            loading: () => [fill(LoadingState(message: l10n.insightsLoading))],
            error: (_, _) => [
              fill(
                ErrorState(
                  title: l10n.insightsErrorTitle,
                  message: l10n.insightsErrorMessage,
                  actionLabel: l10n.homeErrorRetry,
                  onAction: () => ref.invalidate(ledgerProvider),
                ),
              ),
            ],
            data: (entries) => [
              if (ref.watch(firstReadProvider))
                fill(const ReadingState())
              else if (slice == null)
                fill(
                  EmptyState(
                    title: l10n.categoryPageEmptyTitle,
                    message: l10n.categoryPageEmptyMessage,
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    Space.screen,
                    Space.s16,
                    Space.screen,
                    FincyContentInset.of(context) + Space.s16,
                  ),
                  sliver: SliverList.list(
                    children: _content(context, ref, entries, slice),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    WidgetRef ref,
    List<LedgerEntry> entries,
    Slice slice,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final now = ref.watch(nowProvider);
    final ist = istNow(now);
    final lastMonth = DateTime.utc(ist.year, ist.month - 1).month;
    // The month the total sums, spend only (#106).
    final month = (
      fromUtc: istMonthStartUtc(now),
      toUtc: istMonthStartUtc(now, monthsBack: -1),
    );
    final filters = InsightFilters(categories: slice.categories);
    void openSub(String sub) =>
        context.push(periodListRoute(month, sub: sub, insight: filters));

    final percent = percentChange(slice.amount, slice.previous);
    final budget = slice.isOther
        ? null
        : ref
              .watch(budgetUsageProvider)
              .value
              ?.where((b) => b.category == slice.key)
              .firstOrNull;

    return [
      Text(
        l10n.heroSpentLabel(monthName(ist.month, locale)),
        style: FincyType.body.copyWith(color: colors.soft),
      ),
      AmountText(
        slice.amount,
        size: AmountSize.hero,
        alignment: AlignmentDirectional.centerStart,
      ),
      Text(
        percent == null
            ? l10n.insightsChangeNone(monthShort(lastMonth, locale))
            : l10n.insightsChangeVs(
                signedPercent(percent),
                monthShort(lastMonth, locale),
              ),
        style: FincyType.p.copyWith(color: colors.soft),
      ),
      Reveal(
        loading: ref.watch(
          budgetUsageProvider.select((b) => b.isLoading && !b.hasValue),
        ),
        child: budget == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: Space.s16),
                  ListRow(
                    key: const ValueKey('slice-budget'),
                    title: l10n.categoryPageBudget(sliceLabel(l10n, slice)),
                    titleMaxLines: InsightsTokens.titleLines,
                    subtitle: budget.isOver
                        ? l10n.categoryPageBudgetOver(
                            formatRupees(Paise(-budget.remaining.value)),
                            formatRupees(budget.limit),
                          )
                        : l10n.categoryPageBudgetLeft(
                            formatRupees(budget.remaining),
                            formatRupees(budget.limit),
                          ),
                    chevron: true,
                    onTap: () => context.push(
                      Routes.budgetDetail((category: slice.key, custom: null)),
                    ),
                  ),
                  ThreadMeter(
                    value: budget.limit.value == 0
                        ? 0
                        : budget.spent.value / budget.limit.value,
                    color: colors.category(slice.key).dye,
                    label: l10n.categoryPageBudget(sliceLabel(l10n, slice)),
                  ),
                ],
              ),
      ),
      if (slice.subcategories.isNotEmpty) ...[
        const SizedBox(height: Space.s24),
        SectionHeader(title: l10n.categoryPageSubcategories),
        for (final sub in slice.subcategories)
          ListRow(
            key: ValueKey('slice-sub-${sub.key ?? 'none'}'),
            title: sub.key == null
                ? l10n.subcategoryNotSet
                : subcategoryLabel(l10n, slice.key, sub.key!),
            trailing: AmountText(sub.amount),
            onTap: () => openSub(sub.key ?? ''),
          ),
      ],
      CategoryPayments(
        entries: entries,
        categories: slice.categories,
        range: month,
      ),
    ];
  }
}

/// Where the money of [categories] went in [range], and its latest payments:
/// the lower half of a category's page here and in Trends.
class CategoryPayments extends ConsumerWidget {
  const CategoryPayments({
    super.key,
    required this.entries,
    required this.categories,
    required this.range,
  });

  final List<LedgerEntry> entries;
  final Set<String> categories;
  final PeriodRange range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final filters = InsightFilters(categories: categories);
    void open({String? merchantId, String? payee}) => context.push(
      periodListRoute(
        range,
        merchantId: merchantId,
        payee: payee,
        insight: filters,
      ),
    );
    final mine = [
      for (final e in entries)
        if (e.ledgerClass == LedgerClass.spend &&
            categories.contains(e.category) &&
            !e.occurredAt.isBefore(range.fromUtc) &&
            e.occurredAt.isBefore(range.toUtc))
          e,
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final places = <String, List<LedgerEntry>>{};
    for (final e in mine) {
      // Grouped as Top spends and the list a tap opens group them.
      places.putIfAbsent(e.spendKey, () => []).add(e);
    }
    int sum(List<LedgerEntry> list) =>
        list.fold(0, (s, e) => s + e.amount.value);
    final ranked = places.values.toList()
      ..sort((a, b) => sum(b).compareTo(sum(a)));
    final rows = [
      for (final e in mine)
        if (!e.isClubbedMember) e,
    ];
    final linked = linkedCounts(entries);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s24),
        SectionHeader(
          title: l10n.categoryPagePlaces,
          total: '${ranked.length}',
        ),
        ListSearch<List<LedgerEntry>>(
          items: ranked,
          text: (place) =>
              '${_placeName(l10n, place)} ${_placeMeta(l10n, place, sum(place))} '
              '${formatRupees(Paise(sum(place)))}',
          builder: (context, shown) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final place in shown)
                _PlaceRow(
                  entries: place,
                  total: sum(place),
                  onTap: () => open(
                    merchantId: place.first.merchantId,
                    // The engine's name for payments with no payee.
                    payee: place.first.payee?.trim().toLowerCase() ?? 'unknown',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.s24),
        SectionHeader(title: l10n.categoryPagePayments),
        for (final e in rows.take(InsightsTokens.categoryPayments))
          TransactionRow(
            key: ValueKey('category-txn-${e.id}'),
            entry: e,
            now: now,
            linkedCount: linked[e.groupId],
          ),
        const SizedBox(height: Space.s16),
        FincyButton(
          key: const ValueKey('slice-see-payments'),
          label: l10n.categoryPageAll(rows.length),
          kind: FincyButtonKind.secondary,
          onPressed: open,
        ),
      ],
    );
  }
}

String _placeName(AppLocalizations l10n, List<LedgerEntry> entries) =>
    entries.first.merchantName ??
    (entries.first.payee == null
        ? l10n.insightsTopSpendUnnamed
        : entries.first.payeeLabelText(l10n));

String _placeMeta(AppLocalizations l10n, List<LedgerEntry> entries, int total) {
  // A cash part is part of a payment already counted, not another one. A
  // place with nothing but cash parts still counts them.
  final own = entries.where((e) => e.cashPartOf == null).length;
  final count = own == 0 ? entries.length : own;
  return l10n.categoryPagePlaceMeta(
    count,
    formatRupees(Paise(total ~/ count), paise: false),
  );
}

/// One shop or person of the category, with how often and about how much.
class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.entries,
    required this.total,
    required this.onTap,
  });

  final List<LedgerEntry> entries;
  final int total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final first = entries.first;
    return ListRow(
      key: ValueKey('place-${first.id}'),
      leading: ExcludeSemantics(child: TxnTile(entry: first)),
      title: _placeName(l10n, entries),
      subtitle: _placeMeta(l10n, entries, total),
      trailing: AmountText(Paise(total)),
      onTap: onTap,
    );
  }
}
