import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/async_keep.dart';
import '../../app/catch_up.dart';
import '../../app/refresh_actions.dart';
import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/subcategories.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/habits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txinbox_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/dot_arc.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/pill.dart';
import '../../widgets/rings.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../linked/linked_providers.dart';
import '../transaction/transaction_row.dart';
import '../sorting/sorting_providers.dart' show QuestionPeriod;
import '../sorting/uncategorised_line.dart';
import 'filter_chip.dart';
import 'transaction_filter.dart';

/// Every transaction, newest first, with a search box (payee, UPI ID or
/// amount) and filters (category, spent or received, date). A Free user sees
/// the last three IST months; older rows sit behind a locked card that opens
/// the paywall. With [focusSearch] the search box takes focus on open.
class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({
    super.key,
    this.focusSearch = false,
    this.initial = const TransactionFilter(),
  });

  final bool focusSearch;

  /// What the list opens on: the unsure payments, or a chart's own slice (the
  /// link's query, see [TransactionFilter.fromQuery]).
  final TransactionFilter initial;

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  final _search = TextEditingController();
  late TransactionFilter _filter = widget.initial;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _set({
    String? query,
    String? Function()? category,
    String? Function()? subcategory,
    Direction? Function()? direction,
    DatePreset? date,
    bool? unsureOnly,
  }) => setState(
    () => _filter = _filter.copyWith(
      query: query,
      category: category,
      subcategory: subcategory,
      direction: direction,
      date: date,
      unsureOnly: unsureOnly,
    ),
  );

  void _clearLinked() => setState(() => _filter = _filter.withoutLinkedPart());

  void _clear() {
    _search.clear();
    setState(() => _filter = const TransactionFilter());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ledger = ref.watch(ledgerProvider);
    // A deleted own subcategory leaves the filter at once.
    ref.watch(customSubcategoriesProvider);
    Widget fill(Widget state) =>
        SliverFillRemaining(hasScrollBody: true, child: state);
    final period = _warningPeriod(
      ref.watch(nowProvider),
      ref.watch(entitlementProvider).premium,
    );
    // The header is the first sliver in every state and scrolls with the
    // list (prototype), so rows never slide under a fixed bar and get cut.
    return FincyScaffold(
      body: FincyRefresh(
        onRefresh: () => ref.read(catchUpProvider).pull(),
        onHardRefresh: () => hardRefreshWithNote(context, ref),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: FincyScreenHeader(title: l10n.transactionsTitle),
            ),
            // Pinned under the header: it stays put while the list scrolls (#156).
            if (period != null)
              PinnedHeaderSliver(child: UncategorisedLine(period: period)),
            ...ledger.whenKept(
              loading: () => [fill(LoadingState(message: l10n.homeLoading))],
              error: (_, _) => [
                fill(
                  ErrorState(
                    title: l10n.homeErrorTitle,
                    message: l10n.homeErrorMessage,
                    actionLabel: l10n.homeErrorRetry,
                    onAction: () => ref.invalidate(ledgerProvider),
                  ),
                ),
              ],
              data: _content,
            ),
          ],
        ),
      ),
    );
  }

  /// The period the uncategorised line covers: the date filter's range when it
  /// starts before this IST month (Last month, or a range with a start), clipped to
  /// the Free window for Free. Null when there is no line: any, week, this
  /// month, or nothing left after the clip.
  QuestionPeriod? _warningPeriod(DateTime now, bool premium) {
    final monthStart = istMonthStartUtc(now);
    final DateTime from;
    final DateTime to;
    if (_filter.date == DatePreset.lastMonth) {
      from = istMonthStartUtc(now, monthsBack: 1);
      to = monthStart;
    } else if (_filter.from case final f?) {
      // An open end runs to the end of today.
      final today = istNow(now);
      final tomorrow = istDayStartUtc(today.year, today.month, today.day + 1);
      from = istDayStartUtc(f.year, f.month, f.day);
      to = _filter.to == null
          ? tomorrow
          : istDayStartUtc(
              _filter.to!.year,
              _filter.to!.month,
              _filter.to!.day + 1,
            );
    } else {
      return null;
    }
    if (!from.isBefore(monthStart)) return null;
    final cutoff = freeHistoryStartUtc(now);
    final clipped = premium || from.isAfter(cutoff) ? from : cutoff;
    return clipped.isBefore(to) ? (fromUtc: clipped, toUtc: to) : null;
  }

  /// Entries with a day label (a [String]) before each new IST day.
  List<Object> _rows(List<LedgerEntry> entries, DateTime now) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final today = istNow(now);
    final out = <Object>[];
    DateTime? day;
    for (final e in entries) {
      final ist = istNow(e.occurredAt);
      final d = DateTime.utc(ist.year, ist.month, ist.day);
      if (d != day) {
        day = d;
        out.add(
          d == DateTime.utc(today.year, today.month, today.day)
              ? l10n.transactionsToday
              : DateFormat(
                  d.year == today.year ? 'EEE d MMM' : 'EEE d MMM y',
                  locale,
                ).format(d),
        );
      }
      out.add(e);
    }
    return out;
  }

  /// The IST day the month card's ring stands on: the last day of a past
  /// range the dates pick (Last month, or a linked range), else today. Null
  /// with no date range: the figure is then no month's.
  DateTime? _ringDay(DateTime now) {
    final today = istNow(now);
    if (_filter.date == DatePreset.lastMonth) {
      return DateTime.utc(today.year, today.month, 0);
    }
    final from = _filter.from;
    final to = _filter.to;
    if (from == null && to == null) {
      return _filter.date == DatePreset.any ? null : today;
    }
    if (to == null || !to.isBefore(DateTime.utc(today.year, today.month))) {
      return today;
    }
    // A range inside one month stands on that month's last day.
    final oneMonth =
        from != null && from.year == to.year && from.month == to.month;
    return oneMonth ? DateTime.utc(to.year, to.month + 1, 0) : to;
  }

  /// Spent and received over exactly the rows the list shows.
  MonthSummary _sliceSummary(List<LedgerEntry> rows) {
    var spend = 0;
    var income = 0;
    for (final e in rows) {
      if (e.ledgerClass == LedgerClass.spend) spend += e.amount.value;
      if (e.ledgerClass == LedgerClass.income) income += e.amount.value;
    }
    return MonthSummary(
      spend: Paise(spend),
      income: Paise(income),
      needsReview: 0,
    );
  }

  /// The days the totals cover: the linked range, else the date pill, else
  /// all the history the plan shows. Payments picked by a card (a tip, a
  /// habit) have no period of their own: the chip names the card.
  String _period(AppLocalizations l10n, DateTime now, bool premium) {
    final from = _filter.from;
    final to = _filter.to;
    if (from == null && to == null) {
      return switch (_filter.date) {
        DatePreset.week => l10n.transactionsPeriodWeek,
        DatePreset.thisMonth => l10n.transactionsPeriodThisMonth,
        DatePreset.lastMonth => l10n.transactionsPeriodLastMonth,
        DatePreset.any when _filter.ids != null => '',
        DatePreset.any =>
          premium ? l10n.transactionsPeriodAll : l10n.transactionsPeriodFree,
      };
    }
    final locale = Localizations.localeOf(context).toString();
    final withYear = _otherYear(from, to, istNow(now));
    final end = _dayFormat(locale, withYear);
    if (from != null && from == to) return end.format(from);
    final sameMonth =
        from != null &&
        to != null &&
        from.year == to.year &&
        from.month == to.month;
    final start = sameMonth ? DateFormat.d(locale) : end;
    return l10n.transactionsSummaryRange(
      from == null ? '…' : start.format(from),
      to == null ? '…' : end.format(to),
    );
  }

  /// "Spent 1–7 Dec": what the totals count, and over which days.
  String _sliceLabel(
    AppLocalizations l10n,
    String? subject,
    Direction? direction,
    DateTime now,
    bool premium,
  ) {
    final period = _period(l10n, now, premium);
    final received = direction == Direction.credit;
    // With no direction picked the figure is still what was spent.
    if (subject != null && !received) {
      return l10n.transactionsSummaryAt(subject, period).trim();
    }
    return l10n
        .transactionsSummarySlice(received ? 'received' : 'spent', period)
        .trim();
  }

  /// The slivers under the header.
  List<Widget> _content(List<LedgerEntry> ledger) {
    final l10n = AppLocalizations.of(context);
    // A clubbed group shows as its anchor; its payments show on its page.
    final entries = withoutClubbedMembers(ledger);
    final linked = linkedCounts(ledger);
    if (entries.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: true,
          child: EmptyState(
            title: l10n.transactionsEmptyTitle,
            message: l10n.transactionsEmptyMessage,
          ),
        ),
      ];
    }
    final now = ref.watch(nowProvider);
    final premium = ref.watch(entitlementProvider).premium;
    final matched = filterEntries(
      entries,
      _filter,
      now,
      categoryName: (category) => categoryLabel(l10n, category),
    );
    final cutoff = freeHistoryStartUtc(now);
    final visible = premium
        ? matched
        : [
            for (final e in matched)
              if (!e.occurredAt.isBefore(cutoff)) e,
          ];
    final locked = visible.length != matched.length;
    final subject = spendSubject(entries, _filter);
    // An income category chip and a payer's slice hold only received money, so
    // they read as the Received chip does.
    final direction =
        _filter.direction ??
        (_filter.payers != null || kIncomeCategories.contains(_filter.category)
            ? Direction.credit
            : null);
    // The card's amount is spend, or income when received; its payment count
    // is exactly the rows that amount sums (#121).
    final shown = direction ?? Direction.debit;
    // The review and unsure lists hold rows of every class, some with no
    // direction yet: the card counts exactly the rows shown and sums nothing.
    final countsRows =
        (_filter.needsReviewOnly || _filter.unsureOnly) && direction == null;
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
      final rows = _rows(visible, now);
      results = SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Space.screen),
        sliver: SliverList.builder(
          itemCount: rows.length + (locked ? 1 : 0),
          itemBuilder: (context, i) {
            if (i == rows.length) {
              return Padding(
                padding: const EdgeInsets.only(top: Space.s16),
                child: LockedCard(
                  title: l10n.transactionsLockedTitle,
                  benefit: l10n.transactionsLockedBenefit,
                  onUnlock: () => context.push(Routes.paywall),
                ),
              );
            }
            final row = rows[i];
            return row is String
                ? _DayHeader(label: row)
                : TransactionRow(
                    key: ValueKey('txn-row-${(row as LedgerEntry).id}'),
                    entry: row,
                    now: now,
                    linkedCount: linked[row.groupId],
                  );
          },
        ),
      );
    }

    // The filters scroll with the list, so large text never squeezes the rows.
    // While a search is typed the month card steps aside, so the results
    // (or "no match") show above the keyboard instead of under it.
    return [
      SliverToBoxAdapter(
        child: _Filters(
          search: _search,
          autofocus: widget.focusSearch,
          filter: _filter,
          hasCredits: entries.any((e) => e.ledgerClass == LedgerClass.income),
          hasOtherIncome: entries.any(
            (e) => matchesCategory(e, 'other_income'),
          ),
          subject: subject,
          today: istNow(now),
          onQuery: (q) => _set(query: q),
          onCategory: (c) => _set(category: () => c),
          onSubcategory: (s) => _set(subcategory: () => s),
          onDirection: (d) => _set(direction: () => d),
          onDate: (d) => _set(date: d),
          onUnsure: (v) => _set(unsureOnly: v),
          onClearLinked: _clearLinked,
        ),
      ),
      if (_filter.query.trim().isEmpty)
        SliverToBoxAdapter(
          child: _filter.narrowsMonth
              ? _MonthCard(
                  day: _ringDay(now),
                  summary: _sliceSummary(visible),
                  reading: ref.watch(firstReadProvider),
                  count: countsRows
                      ? visible.length
                      : visible.where((e) => matchesDirection(e, shown)).length,
                  label: countsRows
                      ? (_filter.needsReviewOnly
                            ? l10n.transactionsSummaryReview
                            : l10n.transactionsSummaryUnsure)
                      : _sliceLabel(l10n, subject, direction, now, premium),
                  direction: direction,
                  showAmount: !countsRows,
                )
              : _MonthCard(
                  day: istNow(now),
                  summary: ref
                      .watch(monthSummaryProvider(istYearMonth(now)))
                      .value,
                  reading: ref.watch(firstReadProvider),
                  count: [
                    for (final e in entries)
                      if (!e.occurredAt.isBefore(istMonthStartUtc(now)) &&
                          matchesDirection(e, shown) &&
                          (premium || !e.occurredAt.isBefore(cutoff)))
                        e,
                  ].length,
                  label: _filter.direction == Direction.credit
                      ? l10n.transactionsMonthReceived
                      : l10n.transactionsMonthSpent,
                  direction: _filter.direction,
                ),
        ),
      results,
      SliverToBoxAdapter(child: SizedBox(height: inset + Space.s16)),
    ];
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.search,
    required this.autofocus,
    required this.filter,
    required this.hasCredits,
    required this.hasOtherIncome,
    required this.subject,
    required this.today,
    required this.onQuery,
    required this.onCategory,
    required this.onSubcategory,
    required this.onDirection,
    required this.onDate,
    required this.onUnsure,
    required this.onClearLinked,
  });

  final TextEditingController search;
  final bool autofocus;
  final TransactionFilter filter;

  /// Whether the ledger holds a received payment: the income category pills
  /// show then, or when the Received chip is on.
  final bool hasCredits;

  /// Whether the ledger holds a received payment that is not sorted into
  /// another income category (Other income, or still unsorted): then it has a
  /// pill.
  final bool hasOtherIncome;
  final String? subject;

  /// The IST date today, so a date in another year shows its year.
  final DateTime today;
  final ValueChanged<String> onQuery;
  final ValueChanged<String?> onCategory;
  final ValueChanged<String?> onSubcategory;
  final ValueChanged<Direction?> onDirection;
  final ValueChanged<DatePreset> onDate;
  final ValueChanged<bool> onUnsure;
  final VoidCallback onClearLinked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final category = filter.category;
    final chosen = filter.activeSubcategory;
    final subcategories = category == null
        ? const <String>[]
        : subcategoriesOf(category);
    final field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(TxInboxTokens.searchRadius),
      borderSide: BorderSide(color: colors.bg.withValues(alpha: 0)),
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
          // A lit box (#80, prototype `.sp-search`), not an underline.
          child: FincyCard(
            radius: TxInboxTokens.searchRadius,
            child: TextField(
              key: const ValueKey('transactions-search'),
              controller: search,
              autofocus: autofocus,
              textInputAction: TextInputAction.search,
              onChanged: onQuery,
              decoration: InputDecoration(
                hintText: l10n.transactionsSearchHint,
                prefixIcon: Icon(Icons.search_rounded, color: colors.text3),
                border: field,
                enabledBorder: field,
                focusedBorder: field.copyWith(
                  borderSide: BorderSide(color: colors.accent),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: Space.s12),
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.s12),
        if (filter.hasLinkedPart)
          Padding(
            padding: const EdgeInsets.only(
              left: Space.screen,
              right: Space.screen,
              bottom: Space.s8,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _LinkedChip(
                filter: filter,
                subject: subject,
                today: today,
                onClear: onClearLinked,
              ),
            ),
          ),
        pills([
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
          FilterPill(
            label: l10n.transactionsUnsureOnly,
            selected: filter.unsureOnly,
            onSelected: () => onUnsure(!filter.unsureOnly),
          ),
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
          for (final c in [
            ...allCategories(),
            if (hasCredits || filter.direction == Direction.credit)
              ...kIncomeCategories.where((c) => c != 'other_income'),
            if (hasOtherIncome) 'other_income',
          ])
            FilterPill(
              key: ValueKey('category-$c'),
              label: categoryLabel(l10n, c),
              selected: filter.category == c,
              onSelected: () => onCategory(c),
            ),
        ]),
        if (subcategories.isNotEmpty)
          pills([
            FilterPill(
              key: const ValueKey('sub-filter-all'),
              label: l10n.transactionsSubcategoryAll(
                categoryLabel(l10n, category!),
              ),
              selected: chosen == null,
              onSelected: () => onSubcategory(null),
            ),
            for (final s in subcategories)
              FilterPill(
                key: ValueKey('sub-filter-$s'),
                label: subcategoryLabel(l10n, category, s),
                selected: chosen == s,
                onSelected: () => onSubcategory(s),
              ),
            FilterPill(
              key: const ValueKey('sub-filter-none'),
              label: l10n.subcategoryNotSet,
              selected: chosen == '',
              onSelected: () => onSubcategory(''),
            ),
          ]),
        const SizedBox(height: Space.s8),
      ],
    );
  }
}

/// The chip that says which chart slice the list shows (a weekday and time,
/// a date range), with a clear button.
class _LinkedChip extends StatelessWidget {
  const _LinkedChip({
    required this.filter,
    required this.subject,
    required this.today,
    required this.onClear,
  });

  final TransactionFilter filter;

  /// The merchant or payee of a Top spends link.
  final String? subject;
  final DateTime today;
  final VoidCallback onClear;

  String _label(AppLocalizations l10n, String locale) {
    final weekday = filter.weekday;
    final band = filter.band;
    final start =
        HabitsTokens.firstBandHour + (band ?? 0) * HabitsTokens.bandHours;
    final parts = <String>[
      if (filter.needsReviewOnly) l10n.transactionsNeedsReviewChip,
      if (filter.ids != null) filter.title ?? l10n.transactionsSelectedChip,
      ?subject,
      [
        if (weekday != null) weekdayName(weekday, locale, full: true),
        if (band != null)
          formatHourRange(
            start % Duration.hoursPerDay,
            (start + HabitsTokens.bandHours) % Duration.hoursPerDay,
          ),
      ].join(' '),
    ];
    final from = filter.from;
    final to = filter.to;
    final sameMonth =
        from != null &&
        to != null &&
        from.year == to.year &&
        from.month == to.month;
    final withYear = _otherYear(from, to, today);
    if (subject != null && sameMonth) {
      final month = withYear ? DateFormat.yMMM(locale) : DateFormat.MMM(locale);
      parts.add(month.format(from));
    } else if (from != null || to != null) {
      final fmt = _dayFormat(locale, withYear);
      parts.add(
        from != null && from == to
            ? fmt.format(from)
            : l10n.transactionsRangeChip(
                from == null ? '…' : fmt.format(from),
                to == null ? '…' : fmt.format(to),
              ),
      );
    }
    final insight = filter.insight;
    if (insight != null) {
      final cats = insight.categories;
      parts.addAll([
        if (cats != null && cats.length == 1)
          _categoryPart(l10n, cats.first)
        else if (cats != null)
          l10n.transactionsCategoriesChip(cats.length),
        switch (insight.payeeKind) {
          null => '',
          PayeeKind.person => l10n.comparePayeePeople,
          PayeeKind.shop => l10n.comparePayeeShops,
        },
        switch (insight.method) {
          null => '',
          PaymentMethod.upi => l10n.methodUpi,
          PaymentMethod.card => l10n.methodCard,
          PaymentMethod.other => l10n.compareMethodOther,
        },
        switch (insight.dayKind) {
          null => '',
          DayKind.weekday => l10n.compareDayWeekdays,
          DayKind.weekend => l10n.compareDayWeekends,
        },
        switch (insight.dayPart) {
          null => '',
          DayPart.morning => l10n.compareTimeMorning,
          DayPart.afternoon => l10n.compareTimeAfternoon,
          DayPart.evening => l10n.compareTimeEvening,
          DayPart.night => l10n.compareTimeNight,
        },
        insight.bank ?? '',
      ]);
    }
    if (filter.payers case final payers?) {
      // One named payer says who; a set, or payments with no payer, does not.
      parts.add(
        payers.length == 1 && payers.single.isNotEmpty
            ? payers.single
            : l10n.transactionsPayersChip,
      );
    }
    return parts.where((p) => p.isNotEmpty).join(' · ');
  }

  /// The slice's category, with the subcategory its link asked for. A
  /// category pill for another one brings its own subcategory: not this one's.
  String _categoryPart(AppLocalizations l10n, String category) =>
      switch (filter.category == null || filter.category == category
      ? filter.activeSubcategory
      : null) {
        null => categoryLabel(l10n, category),
        '' => l10n.categoryWithSubcategory(
          categoryLabel(l10n, category),
          l10n.subcategoryNotSet,
        ),
        final sub => categoryLabel(l10n, pickOf(category, sub)),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final label = _label(l10n, Localizations.localeOf(context).toString());
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: l10n.transactionsClearChip(label),
      child: InkWell(
        key: const ValueKey('transactions-linked-chip'),
        onTap: onClear,
        borderRadius: BorderRadius.circular(Radii.pill),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Center(
            widthFactor: 1,
            child: FincyCard(
              radius: Radii.pill,
              selected: true,
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s16,
                vertical: Space.s8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.labelLarge!.copyWith(color: colors.text),
                    ),
                  ),
                  const SizedBox(width: Space.s8),
                  Icon(
                    Icons.close_rounded,
                    size: Space.s16,
                    color: colors.text2,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `5 Dec`, or `5 Dec 2025` [withYear].
DateFormat _dayFormat(String locale, bool withYear) =>
    DateFormat(withYear ? 'd MMM y' : 'd MMM', locale);

/// Whether an end of the range is in another year than [today].
bool _otherYear(DateTime? from, DateTime? to, DateTime today) =>
    [?from, ?to].any((d) => d.year != today.year);

/// The day label over a group of rows (prototype `.dayh`).
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s16, bottom: Space.s4),
    child: Semantics(
      header: true,
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.bodySmall!.copyWith(color: context.fincyColors.text3),
      ),
    ),
  );
}

/// The month at a glance: rings around the month and a dot arc of how far
/// through it we are, the spent total, what came in and how many payments
/// (prototype `.txsum`).
class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.day,
    required this.summary,
    required this.reading,
    required this.count,
    required this.label,
    required this.direction,
    this.showAmount = true,
  });

  /// The IST day the ring stands on: its month is named, and the arc is lit
  /// up to it. Null for no ring.
  final DateTime? day;

  /// False on a list that only counts its rows (to review, unsure).
  final bool showAmount;

  /// Null while the totals load or could not be read.
  final MonthSummary? summary;

  /// The ledger is not settled: the totals would be half-counted, so the card
  /// says it is reading them instead (#95).
  final bool reading;
  final int count;

  /// What the figure counts: "Spent this month" or a filter's "Spent 1–7 Dec".
  final String label;

  /// Received view: the figure is what came in, and there is no "in" pill.
  final Direction? direction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final waiting = reading || summary?.settled == false;
    final s = waiting ? null : summary;
    final received = direction == Direction.credit;
    return Padding(
      padding: const EdgeInsets.only(
        left: Space.screen,
        right: Space.screen,
        top: Space.s8,
      ),
      child: FincyCard(
        key: const ValueKey('transactions-month-card'),
        padding: FincyCard.inset,
        child: Row(
          children: [
            if (day case final day?) ...[
              _MonthRing(day: day),
              const SizedBox(width: Space.s12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                  const SizedBox(height: Space.s4),
                  if (!showAmount)
                    const SizedBox.shrink()
                  else if (waiting)
                    Text(
                      l10n.stateReadingTitle,
                      style: text.titleLarge!.copyWith(color: colors.text2),
                    )
                  else if (s == null)
                    Text('—', style: text.headlineMedium)
                  else
                    AmountText(
                      received ? s.income : s.spend,
                      sign: received ? AmountSign.income : AmountSign.spend,
                      size: AmountSize.large,
                      alignment: AlignmentDirectional.centerStart,
                    ),
                  if (showAmount) const SizedBox(height: Space.s8),
                  Wrap(
                    spacing: Space.s8,
                    runSpacing: Space.s8,
                    children: [
                      if (showAmount &&
                          s != null &&
                          !received &&
                          s.income.value > 0)
                        _InPill(
                          label: l10n.transactionsMonthIn(
                            formatRupees(s.income, sign: AmountSign.income),
                          ),
                        ),
                      FincyPill(label: l10n.transactionsMonthPayments(count)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The rings around [day]'s month, its arc lit up to that day.
class _MonthRing extends StatelessWidget {
  const _MonthRing({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final days = DateUtils.getDaysInMonth(day.year, day.month);
    final month = DateFormat.MMM(locale).format(day);
    return Semantics(
      label: l10n.transactionsMonthLabel(month, day.day, days),
      excludeSemantics: true,
      child: Rings(
        size: TxInboxTokens.monthRings,
        ringCount: 2,
        center: Stack(
          alignment: Alignment.center,
          children: [
            DotArc(
              total: TxInboxTokens.monthArcDots,
              lit: (TxInboxTokens.monthArcDots * day.day / days).round(),
              teal: 1,
              radius: TxInboxTokens.monthArcRadius,
            ),
            Text(month, style: Theme.of(context).textTheme.labelLarge),
          ],
        ),
      ),
    );
  }
}

/// The teal "+amount in" pill (prototype `.pill.ac`).
class _InPill extends StatelessWidget {
  const _InPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: TxInboxTokens.inFillAlpha),
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(
          color: colors.accent.withValues(alpha: TxInboxTokens.inLineAlpha),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.pillHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s12,
            vertical: Space.s4,
          ),
          // Centre the label in the pill's minimum height.
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelMedium!.copyWith(color: colors.accent),
            ),
          ),
        ),
      ),
    );
  }
}
