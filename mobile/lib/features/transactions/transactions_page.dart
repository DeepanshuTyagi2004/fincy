import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../transaction/transaction_row.dart';
import 'filter_chip.dart';
import 'transaction_filter.dart';

/// Every transaction, newest first, with a search box (payee, UPI ID or
/// amount) and filters (category, spent or received, date). A Free user sees
/// the last three IST months; older rows sit behind a locked card that opens
/// the paywall. With [focusSearch] the search box takes focus on open.
class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key, this.focusSearch = false});

  final bool focusSearch;

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  final _search = TextEditingController();
  TransactionFilter _filter = const TransactionFilter();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _set({
    String? query,
    String? Function()? category,
    Direction? Function()? direction,
    DatePreset? date,
  }) => setState(
    () => _filter = TransactionFilter(
      query: query ?? _filter.query,
      category: category == null ? _filter.category : category(),
      direction: direction == null ? _filter.direction : direction(),
      date: date ?? _filter.date,
    ),
  );

  void _clear() {
    _search.clear();
    setState(() => _filter = const TransactionFilter());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ledger = ref.watch(ledgerProvider);
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.transactionsTitle),
          Expanded(
            child: ledger.when(
              loading: () => LoadingState(message: l10n.homeLoading),
              error: (_, _) => ErrorState(
                title: l10n.homeErrorTitle,
                message: l10n.homeErrorMessage,
                actionLabel: l10n.homeErrorRetry,
                onAction: () => ref.invalidate(ledgerProvider),
              ),
              data: _content,
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(List<LedgerEntry> entries) {
    final l10n = AppLocalizations.of(context);
    if (entries.isEmpty) {
      return EmptyState(
        title: l10n.transactionsEmptyTitle,
        message: l10n.transactionsEmptyMessage,
      );
    }
    final now = ref.watch(nowProvider);
    final premium = ref.watch(entitlementProvider).premium;
    final matched = filterEntries(entries, _filter, now);
    final cutoff = freeHistoryStartUtc(now);
    final visible = premium
        ? matched
        : [
            for (final e in matched)
              if (!e.occurredAt.isBefore(cutoff)) e,
          ];
    final locked = visible.length != matched.length;
    final inset = FincyContentInset.of(context);

    final Widget results;
    if (visible.isEmpty && !locked) {
      results = SliverFillRemaining(
        hasScrollBody: true,
        child: EmptyState(
          icon: Icons.search_off_rounded,
          title: l10n.transactionsNoMatchTitle,
          message: l10n.transactionsNoMatchMessage,
          actionLabel: l10n.transactionsClearFilters,
          onAction: _clear,
        ),
      );
    } else {
      results = SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Space.screen),
        sliver: SliverList.builder(
          itemCount: visible.length + (locked ? 1 : 0),
          itemBuilder: (context, i) => i == visible.length
              ? Padding(
                  padding: const EdgeInsets.only(top: Space.s16),
                  child: LockedCard(
                    title: l10n.transactionsLockedTitle,
                    benefit: l10n.transactionsLockedBenefit,
                    onUnlock: () => context.push(Routes.paywall),
                  ),
                )
              : TransactionRow(
                  key: ValueKey('txn-row-${visible[i].id}'),
                  entry: visible[i],
                  now: now,
                ),
        ),
      );
    }

    // The filters scroll with the list, so large text never squeezes the rows.
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _Filters(
            search: _search,
            autofocus: widget.focusSearch,
            filter: _filter,
            onQuery: (q) => _set(query: q),
            onCategory: (c) => _set(category: () => c),
            onDirection: (d) => _set(direction: () => d),
            onDate: (d) => _set(date: d),
          ),
        ),
        results,
        SliverToBoxAdapter(child: SizedBox(height: inset + Space.s16)),
      ],
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.search,
    required this.autofocus,
    required this.filter,
    required this.onQuery,
    required this.onCategory,
    required this.onDirection,
    required this.onDate,
  });

  final TextEditingController search;
  final bool autofocus;
  final TransactionFilter filter;
  final ValueChanged<String> onQuery;
  final ValueChanged<String?> onCategory;
  final ValueChanged<Direction?> onDirection;
  final ValueChanged<DatePreset> onDate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;

    Widget wrapped(List<Widget> children) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.screen),
      child: Wrap(spacing: Space.s8, children: children),
    );

    Widget pills(List<Widget> children) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Space.screen),
      child: Row(
        children: [
          for (final c in children) ...[c, const SizedBox(width: Space.s8)],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screen),
          child: TextField(
            key: const ValueKey('transactions-search'),
            controller: search,
            autofocus: autofocus,
            textInputAction: TextInputAction.search,
            onChanged: onQuery,
            decoration: InputDecoration(
              hintText: l10n.transactionsSearchHint,
              prefixIcon: Icon(Icons.search_rounded, color: colors.text3),
            ),
          ),
        ),
        wrapped([
          FilterPill(
            label: l10n.transactionsDirectionAll,
            selected: filter.direction == null,
            onSelected: () => onDirection(null),
          ),
          FilterPill(
            label: l10n.transactionsDirectionSpent,
            selected: filter.direction == Direction.debit,
            onSelected: () => onDirection(Direction.debit),
          ),
          FilterPill(
            label: l10n.transactionsDirectionReceived,
            selected: filter.direction == Direction.credit,
            onSelected: () => onDirection(Direction.credit),
          ),
        ]),
        wrapped([
          for (final (preset, label) in [
            (DatePreset.any, l10n.transactionsDateAny),
            (DatePreset.week, l10n.transactionsDateWeek),
            (DatePreset.thisMonth, l10n.transactionsDateThisMonth),
            (DatePreset.lastMonth, l10n.transactionsDateLastMonth),
          ])
            FilterPill(
              label: label,
              selected: filter.date == preset,
              onSelected: () => onDate(preset),
            ),
        ]),
        pills([
          FilterPill(
            label: l10n.transactionsCategoryAll,
            selected: filter.category == null,
            onSelected: () => onCategory(null),
          ),
          for (final c in kCategories)
            FilterPill(
              key: ValueKey('category-$c'),
              label: categoryLabel(l10n, c),
              selected: filter.category == c,
              onSelected: () => onCategory(c),
            ),
        ]),
        const SizedBox(height: Space.s8),
      ],
    );
  }
}
