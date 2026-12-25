import 'dart:async';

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
import '../../app/import_controller.dart'
    show platformProvider, smsPermissionGrantedProvider;
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/subcategories.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/habits_tokens.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/drawer_wrap.dart';
import '../categories/subcategory_box.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/poster_text.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/fincy_date_picker.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/fincy_toggle.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/search_field.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../../widgets/silk_panel.dart';
import '../../widgets/day_heading.dart';
import '../../widgets/list_search.dart';
import '../linked/linked_providers.dart';
import '../transaction/entry_display.dart';
import '../transaction/transaction_row.dart';
import '../sorting/sorting_providers.dart' show QuestionPeriod;
import '../sorting/uncategorised_line.dart';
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

  Future<void> _pickDates() async {
    final ist = istNow(ref.read(nowProvider));
    final from = _filter.from;
    final to = _filter.to;
    final picked = await showFincyDateRangePicker(
      context,
      today: DateTime(ist.year, ist.month, ist.day),
      initial: from == null || to == null
          ? null
          : DateTimeRange(
              start: DateTime(from.year, from.month, from.day),
              end: DateTime(to.year, to.month, to.day),
            ),
      summary: _rangeSummary,
    );
    if (picked == null || !mounted) return;
    setState(() => _filter = _filter.withDates(picked.start, picked.end));
  }

  /// What the list would hold over [range]: the total and count, on silk.
  Widget _rangeSummary(
    BuildContext context,
    DateTimeRange range,
    String words,
  ) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final received = _filter.direction == Direction.credit;
    final shown = received ? Direction.credit : Direction.debit;
    final rows = [
      for (final e in _filtered(
        withoutClubbedMembers(ref.read(ledgerProvider).value ?? const []),
        _filter.withDates(range.start, range.end),
      ).visible)
        if (matchesDirection(e, shown)) e,
    ];
    const ink = Pigments.onBrass;
    return SilkPanel(
      key: const ValueKey('date-summary'),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.screen,
        vertical: Space.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            words,
            key: const ValueKey('date-says'),
            style: text.bodyMedium!.copyWith(color: ink),
          ),
          const SizedBox(height: Space.s8),
          AmountText(
            _sum(rows, shown),
            size: AmountSize.hero,
            color: ink,
            alignment: AlignmentDirectional.centerStart,
          ),
          Text(
            received
                ? l10n.transactionsRangeReceived(rows.length)
                : l10n.transactionsRangeSpent(rows.length),
            style: text.bodyMedium!.copyWith(color: ink),
          ),
        ],
      ),
    );
  }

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
              child: FincyScreenHeader(
                title: l10n.transactionsTitle,
                action: ledger.value == null
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FincyIconButton(
                            key: const ValueKey('transactions-dates'),
                            icon: Icons.calendar_today_outlined,
                            label: l10n.transactionsPickDates,
                            onPressed: () => unawaited(_pickDates()),
                          ),
                          FincyIconButton(
                            key: const ValueKey('transactions-filter'),
                            icon: Icons.filter_list_rounded,
                            label: l10n.transactionsFilter,
                            onPressed: () => unawaited(_openFilters()),
                          ),
                        ],
                      ),
              ),
            ),
            // Pinned under the header: it stays put while the list scrolls (#156).
            PinnedHeaderSliver(
              child: Reveal(
                child: period == null
                    ? null
                    : UncategorisedLine(period: period),
              ),
            ),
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

  /// The entries split by IST day, newest day first, each with its label.
  List<(DateTime, List<LedgerEntry>)> _days(
    List<LedgerEntry> entries,
    DateTime now,
  ) {
    final out = <(DateTime, List<LedgerEntry>)>[];
    DateTime? day;
    for (final e in entries) {
      final ist = istNow(e.occurredAt);
      final d = DateTime.utc(ist.year, ist.month, ist.day);
      if (d != day) {
        day = d;
        out.add((d, []));
      }
      out.last.$2.add(e);
    }
    return out;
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

  /// What [filter] matches among [entries] (clubbed members already left
  /// out), and the part of it the plan shows.
  ({List<LedgerEntry> matched, List<LedgerEntry> visible}) _filtered(
    List<LedgerEntry> entries,
    TransactionFilter filter,
  ) {
    final l10n = AppLocalizations.of(context);
    final now = ref.read(nowProvider);
    final linked = linkedCounts(entries);
    final matched = filterEntries(
      entries,
      filter,
      now,
      categoryName: (category) => categoryLabel(l10n, category),
      rowText: (e) =>
          '${e.payeeLabelText(l10n)} '
          '${e.typeLabel(l10n, linkedCount: linked[e.groupId])}',
    );
    if (ref.read(entitlementProvider).premium) {
      return (matched: matched, visible: matched);
    }
    final cutoff = freeHistoryStartUtc(now);
    return (
      matched: matched,
      visible: [
        for (final e in matched)
          if (!e.occurredAt.isBefore(cutoff)) e,
      ],
    );
  }

  /// The filter sheet. Every choice applies at once; the button closes it.
  Future<void> _openFilters() => showFincyBottomSheet<void>(
    context,
    title: AppLocalizations.of(context).transactionsFilter,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setSheet) {
        final entries = withoutClubbedMembers(
          ref.read(ledgerProvider).value ?? const [],
        );
        void change(VoidCallback apply) {
          apply();
          setSheet(() {});
        }

        return _FilterSheet(
          filter: _filter,
          hasCredits: entries.any((e) => e.ledgerClass == LedgerClass.income),
          hasOtherIncome: entries.any(
            (e) => matchesCategory(e, 'other_income'),
          ),
          count: _filtered(entries, _filter).visible.length,
          onDirection: (d) => change(() => _set(direction: () => d)),
          onDate: (d) => change(() => _set(date: d)),
          onPickDates: () async {
            await _pickDates();
            if (sheet.mounted) setSheet(() {});
          },
          onCategory: (c) => change(() => _set(category: () => c)),
          onSubcategory: (c) => change(() => _set(subcategory: () => c)),
          onUnsure: (v) => change(() => _set(unsureOnly: v)),
          onDone: () => Navigator.of(sheet).pop(),
        );
      },
    ),
  );

  /// What the near miss holds: who and how much, and over which days.
  String? _nearWhy(
    AppLocalizations l10n,
    List<LedgerEntry> rows,
    bool wrongSide,
    DateTime now,
    bool premium,
  ) {
    // The side the rows are on: the one not chosen, or the chosen one.
    final received = wrongSide
        ? _filter.direction != Direction.credit
        : _filter.direction == Direction.credit;
    final total = _sum(rows, received ? Direction.credit : Direction.debit);
    if (total.value == 0) return null;
    final names = {for (final e in rows) e.payeeLabelText(l10n)};
    final who = names.length == 1 ? names.single : null;
    final dated =
        wrongSide &&
        (_filter.date != DatePreset.any ||
            _filter.from != null ||
            _filter.to != null);
    final amount = formatRupees(total);
    final base = switch ((received, who)) {
      (false, final String name) => l10n.transactionsNearTook(name, amount),
      (true, final String name) => l10n.transactionsNearSent(name, amount),
      (false, null) => l10n.transactionsNearPaidOut(amount),
      (true, null) => l10n.transactionsNearGotIn(amount),
    };
    return l10n.transactionsNearSentence(
      dated ? '$base ${_period(l10n, now, premium)}' : base,
    );
  }

  /// The slivers under the header.
  List<Widget> _content(List<LedgerEntry> ledger) {
    final l10n = AppLocalizations.of(context);
    // A clubbed group shows as its anchor; its payments show on its page.
    final entries = withoutClubbedMembers(ledger);
    final linked = linkedCounts(ledger);
    if (entries.isEmpty) {
      // Without SMS access nothing will be found: say so, as Home does.
      final smsOff =
          ref.watch(platformProvider) == TargetPlatform.android &&
          ref.watch(smsPermissionGrantedProvider) == false;
      void add() => context.push(Routes.add);
      return [
        SliverFillRemaining(
          hasScrollBody: true,
          child: smsOff
              ? EmptyState(
                  title: l10n.homePermissionTitle,
                  message: l10n.homePermissionMessage,
                  actionLabel: l10n.homePermissionAction,
                  // The disclosure comes first.
                  onAction: () => context.push('/onboarding/sms'),
                  secondaryLabel: l10n.homeEmptyAdd,
                  onSecondary: add,
                )
              : EmptyState(
                  title: l10n.transactionsEmptyTitle,
                  message: l10n.transactionsEmptyMessage,
                  actionLabel: l10n.homeEmptyAdd,
                  onAction: add,
                ),
        ),
      ];
    }
    final now = ref.watch(nowProvider);
    final premium = ref.watch(entitlementProvider).premium;
    final (:matched, :visible) = _filtered(entries, _filter);
    final cutoff = freeHistoryStartUtc(now);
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

    // Nothing under Spent or Received, but the other side has some; else
    // nothing in the chosen dates, but something at another time.
    var nearMiss = const <LedgerEntry>[];
    var wrongSide = false;
    if (visible.isEmpty && !locked) {
      if (_filter.direction case final chosen?) {
        final other = chosen == Direction.credit
            ? Direction.debit
            : Direction.credit;
        nearMiss = _filtered(
          entries,
          _filter.copyWith(direction: () => other),
        ).visible;
        wrongSide = nearMiss.isNotEmpty;
      }
      if (nearMiss.isEmpty && _filter.date != DatePreset.any) {
        nearMiss = _filtered(
          entries,
          _filter.copyWith(date: DatePreset.any),
        ).visible;
      }
    }

    // Near misses sit under no day, so they keep their date.
    TransactionRow rowOf(LedgerEntry e, {bool underDay = true}) =>
        TransactionRow(
          key: ValueKey('txn-row-${e.id}'),
          entry: e,
          now: now,
          linkedCount: linked[e.groupId],
          underDay: underDay,
        );

    final Widget results;
    if (nearMiss.isNotEmpty) {
      results = SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s12),
        sliver: SliverList.list(
          children: [
            _NearMiss(
              title: wrongSide
                  ? (_filter.direction == Direction.credit
                        ? l10n.transactionsNearReceived(nearMiss.length)
                        : l10n.transactionsNearSpent(nearMiss.length))
                  : l10n.transactionsNearDates(nearMiss.length),
              why: _nearWhy(l10n, nearMiss, wrongSide, now, premium),
              onShow: () => wrongSide
                  ? _set(direction: () => null)
                  : _set(date: DatePreset.any),
              onClear: _clear,
            ),
            const SizedBox(height: Space.s32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(title: l10n.transactionsAlmost),
                  for (final e in nearMiss.take(_almost))
                    rowOf(e, underDay: false),
                ],
              ),
            ),
          ],
        ),
      );
    } else if (visible.isEmpty && !locked) {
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
      final days = _days(visible, now);
      results = SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s12),
        sliver: SliverList.builder(
          itemCount: days.length + (locked ? 1 : 0),
          itemBuilder: (context, i) {
            if (i == days.length) {
              return Padding(
                padding: const EdgeInsets.only(top: Space.s16),
                child: LockedCard(
                  title: l10n.transactionsLockedTitle,
                  benefit: l10n.transactionsLockedBenefit,
                  onUnlock: () => context.push(Routes.paywall),
                ),
              );
            }
            final (day, rows) = days[i];
            return Padding(
              padding: const EdgeInsets.only(top: Space.s12),
              child: _DayCard(
                day: day,
                now: now,
                total: _sum(rows, shown),
                children: [for (final e in rows) rowOf(e)],
              ),
            );
          },
        ),
      );
    }

    final _MonthCard card;
    if (_filter.narrowsMonth) {
      card = _MonthCard(
        summary: _sliceSummary(visible),
        reading: ref.watch(firstReadProvider),
        rows: countsRows
            ? visible
            : [
                for (final e in visible)
                  if (matchesDirection(e, shown)) e,
              ],
        label: countsRows
            ? (_filter.needsReviewOnly
                  ? l10n.transactionsSummaryReview
                  : l10n.transactionsSummaryUnsure)
            : _sliceLabel(l10n, subject, direction, now, premium),
        direction: direction,
        showAmount: !countsRows,
      );
    } else {
      final month = monthName(
        istNow(now).month,
        Localizations.localeOf(context).toString(),
      );
      card = _MonthCard(
        summary: ref.watch(monthSummaryProvider(istYearMonth(now))).value,
        reading: ref.watch(firstReadProvider),
        rows: [
          for (final e in entries)
            if (!e.occurredAt.isBefore(istMonthStartUtc(now)) &&
                matchesDirection(e, shown) &&
                (premium || !e.occurredAt.isBefore(cutoff)))
              e,
        ],
        label: _filter.direction == Direction.credit
            ? l10n.transactionsReceivedIn(month)
            : l10n.transactionsSpentIn(month),
        direction: _filter.direction,
      );
    }

    // While a search is typed the month card steps aside, so the results
    // (or "no match") show above the keyboard instead of under it.
    return [
      SliverToBoxAdapter(
        child: Reveal(
          child: _filter.query.trim().isEmpty && nearMiss.isEmpty ? card : null,
        ),
      ),
      SliverToBoxAdapter(
        child: _Filters(
          search: _search,
          autofocus: widget.focusSearch,
          filter: _filter,
          subject: subject,
          today: istNow(now),
          onQuery: (q) => _set(query: q),
          onDirection: (d) => _set(direction: () => d),
          onDate: (d) => _set(date: d),
          onCategory: (c) => _set(category: () => c),
          onUnsure: (v) => _set(unsureOnly: v),
          onClearLinked: _clearLinked,
        ),
      ),
      results,
      SliverToBoxAdapter(child: SizedBox(height: inset + Space.s16)),
    ];
  }
}

/// Rows of the near miss list.
const _almost = 5;

/// What [rows] add up to in [direction]: spend, or income.
Paise _sum(List<LedgerEntry> rows, Direction direction) => Paise(
  rows.fold(
    0,
    (total, e) =>
        matchesDirection(e, direction) ? total + e.amount.value : total,
  ),
);

/// The date presets and their words.
List<(DatePreset, String)> _presets(AppLocalizations l10n) => [
  (DatePreset.any, l10n.transactionsDateAny),
  (DatePreset.week, l10n.transactionsDateWeek),
  (DatePreset.thisMonth, l10n.transactionsDateThisMonth),
  (DatePreset.lastMonth, l10n.transactionsDateLastMonth),
];

/// The search box, the Spent and Received tabs and what else narrows the list.
class _Filters extends StatelessWidget {
  const _Filters({
    required this.search,
    required this.autofocus,
    required this.filter,
    required this.subject,
    required this.today,
    required this.onQuery,
    required this.onDirection,
    required this.onDate,
    required this.onCategory,
    required this.onUnsure,
    required this.onClearLinked,
  });

  final TextEditingController search;
  final bool autofocus;
  final TransactionFilter filter;
  final String? subject;

  /// The IST date today, so a date in another year shows its year.
  final DateTime today;
  final ValueChanged<String> onQuery;
  final ValueChanged<Direction?> onDirection;
  final ValueChanged<DatePreset> onDate;
  final ValueChanged<String?> onCategory;
  final ValueChanged<bool> onUnsure;
  final VoidCallback onClearLinked;

  static const _directions = [null, Direction.debit, Direction.credit];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final category = filter.category;
    final chosen = filter.activeSubcategory;
    Widget remove(String key, String label, VoidCallback onTap) => FincyChip(
      key: ValueKey(key),
      label: label,
      icon: Icons.close_rounded,
      semanticsLabel: l10n.transactionsClearChip(label),
      onTap: onTap,
    );
    final chips = [
      if (filter.hasLinkedPart)
        _LinkedChip(
          key: const ValueKey('transactions-linked-chip'),
          filter: filter,
          subject: subject,
          today: today,
          onClear: onClearLinked,
        ),
      if (filter.date != DatePreset.any)
        remove(
          'active-date',
          _presets(l10n).firstWhere((p) => p.$1 == filter.date).$2,
          () => onDate(DatePreset.any),
        ),
      if (category != null)
        remove(
          'active-category',
          chosen == null || chosen.isEmpty
              ? categoryLabel(l10n, category)
              : categoryLabel(l10n, pickOf(category, chosen)),
          () => onCategory(null),
        ),
      if (filter.unsureOnly)
        remove(
          'active-unsure',
          l10n.transactionsUnsureOnly,
          () => onUnsure(false),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(
        left: Space.screen,
        right: Space.screen,
        top: Space.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FincySearchField(
            fieldKey: const ValueKey('transactions-search'),
            hint: l10n.transactionsSearchHint,
            controller: search,
            autofocus: autofocus,
            onChanged: onQuery,
          ),
          Reveal(
            child: chips.isEmpty
                ? null
                : MorphSize(
                    child: Padding(
                      padding: const EdgeInsets.only(top: Space.s8),
                      child: Wrap(
                        spacing: Space.s8,
                        runSpacing: Space.s4,
                        children: chips,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: Space.s8),
          FincySegmented(
            keyPrefix: 'transactions-direction',
            labels: [
              l10n.transactionsDirectionAll,
              l10n.transactionsDirectionSpent,
              l10n.transactionsDirectionReceived,
            ],
            selected: _directions.indexOf(filter.direction),
            onChanged: (i) => onDirection(_directions[i]),
          ),
        ],
      ),
    );
  }
}

/// Every filter at once: money, dates, category (and its subcategory) and the
/// unsure payments.
class _FilterSheet extends StatelessWidget {
  const _FilterSheet({
    required this.filter,
    required this.hasCredits,
    required this.hasOtherIncome,
    required this.count,
    required this.onDirection,
    required this.onDate,
    required this.onPickDates,
    required this.onCategory,
    required this.onSubcategory,
    required this.onUnsure,
    required this.onDone,
  });

  final TransactionFilter filter;

  /// Whether the ledger holds a received payment: the income category chips
  /// show then, or when the Received tab is on.
  final bool hasCredits;

  /// Whether the ledger holds a received payment that is not sorted into
  /// another income category (Other income, or still unsorted): then it has a
  /// chip.
  final bool hasOtherIncome;

  /// The payments the choices leave.
  final int count;
  final ValueChanged<Direction?> onDirection;
  final ValueChanged<DatePreset> onDate;
  final VoidCallback onPickDates;
  final ValueChanged<String?> onCategory;
  final ValueChanged<String?> onSubcategory;
  final ValueChanged<bool> onUnsure;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final category = filter.category;
    final chosen = filter.activeSubcategory;
    final subcategories = category == null
        ? const <String>[]
        : subcategoriesOf(category);

    Widget label(String words) => Padding(
      padding: const EdgeInsets.only(top: Space.s16, bottom: Space.s8),
      child: Text(words, style: text.bodySmall!.copyWith(color: colors.soft)),
    );
    Widget chips(List<Widget> children) =>
        Wrap(spacing: Space.s8, runSpacing: Space.s4, children: children);
    Widget sub(String key, String words, String? value) => FincyChip(
      key: ValueKey(key),
      label: words,
      category: category,
      selected: chosen == value,
      single: true,
      onTap: () => onSubcategory(value),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        label(l10n.transactionsFilterMoney),
        FincySegmented(
          keyPrefix: 'filter-direction',
          labels: [
            l10n.transactionsDirectionAll,
            l10n.transactionsDirectionSpent,
            l10n.transactionsDirectionReceived,
          ],
          selected: _Filters._directions.indexOf(filter.direction),
          onChanged: (i) => onDirection(_Filters._directions[i]),
        ),
        label(l10n.txnWhen),
        chips([
          for (final (preset, words) in _presets(l10n))
            FincyChip(
              key: ValueKey('filter-date-${preset.name}'),
              label: words,
              selected: filter.date == preset && filter.from == null,
              single: true,
              onTap: () => onDate(preset),
            ),
          FincyChip(
            key: const ValueKey('filter-date-pick'),
            label: l10n.transactionsPickDates,
            icon: Icons.calendar_today_outlined,
            selected: filter.from != null,
            onTap: onPickDates,
          ),
        ]),
        label(l10n.transactionsFilterCategory),
        ListSearch<String>(
          items: [
            ...allCategories(),
            if (hasCredits || filter.direction == Direction.credit)
              ...kIncomeCategories.where((c) => c != 'other_income'),
            if (hasOtherIncome) 'other_income',
          ],
          text: (c) => categoryLabel(l10n, c),
          hint: l10n.categorySearchOnly,
          builder: (context, shown) => DrawerWrap(
            spacing: Space.s8,
            runSpacing: Space.s4,
            items: [
              for (final c in shown)
                (
                  item: FincyChip(
                    key: ValueKey('category-$c'),
                    label: categoryLabel(l10n, c),
                    category: c,
                    icon: categoryIcon(c),
                    selected: category == c,
                    expanded: subcategoriesOf(c).isEmpty ? null : category == c,
                    single: true,
                    // A second tap takes the choice back.
                    onTap: () => onCategory(category == c ? null : c),
                  ),
                  drawer: category == c && subcategories.isNotEmpty
                      ? SubcategoryBox(
                          category: c,
                          child: chips([
                            sub(
                              'sub-filter-all',
                              l10n.transactionsSubcategoryAll(
                                categoryLabel(l10n, c),
                              ),
                              null,
                            ),
                            for (final s in subcategories)
                              sub(
                                'sub-filter-$s',
                                subcategoryLabel(l10n, c, s),
                                s,
                              ),
                            sub('sub-filter-none', l10n.subcategoryNotSet, ''),
                          ]),
                        )
                      : null,
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.s16),
        Divider(height: 1, color: colors.line),
        Row(
          children: [
            Expanded(
              child: ExcludeSemantics(
                child: Text(l10n.transactionsOnlyUnsure, style: text.bodyLarge),
              ),
            ),
            FincyToggle(
              key: const ValueKey('filter-unsure'),
              label: l10n.transactionsOnlyUnsure,
              value: filter.unsureOnly,
              onChanged: onUnsure,
            ),
          ],
        ),
        const SizedBox(height: Space.s16),
        FincyButton(
          key: const ValueKey('filter-done'),
          label: l10n.transactionsShowPayments(count),
          onPressed: onDone,
        ),
      ],
    );
  }
}

/// The chip that says which chart slice the list shows (a weekday and time,
/// a date range), with a clear button.
class _LinkedChip extends StatelessWidget {
  const _LinkedChip({
    super.key,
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
    final label = _label(l10n, Localizations.localeOf(context).toString());
    return FincyChip(
      label: label,
      icon: Icons.close_rounded,
      selected: true,
      semanticsLabel: l10n.transactionsClearChip(label),
      onTap: onClear,
    );
  }
}

/// `5 Dec`, or `5 Dec 2025` [withYear].
DateFormat _dayFormat(String locale, bool withYear) =>
    DateFormat(withYear ? 'd MMM y' : 'd MMM', locale);

/// Whether an end of the range is in another year than [today].
bool _otherYear(DateTime? from, DateTime? to, DateTime today) =>
    [?from, ?to].any((d) => d.year != today.year);

/// One day's payments on a card, under the day and what it adds up to.
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.now,
    required this.total,
    required this.children,
  });

  final DateTime day;
  final DateTime now;
  final Paise total;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return FincyCard(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s16,
        vertical: Space.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DayHeading(
            day: day,
            now: now,
            total: total.value > 0 ? formatRupees(total) : null,
          ),
          ...children,
        ],
      ),
    );
  }
}

/// Nothing matched, but loosening one filter would: says what, and shows it.
class _NearMiss extends StatelessWidget {
  const _NearMiss({
    required this.title,
    required this.why,
    required this.onShow,
    required this.onClear,
  });

  final String title;
  final String? why;
  final VoidCallback onShow;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Space.s16),
      child: SilkPanel(
        // The colours inside come from the card, which is opposite the page.
        child: Builder(
          builder: (context) {
            final text = Theme.of(context).textTheme;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: Space.s48),
                PosterText(title, style: text.headlineLarge!),
                if (why != null) ...[
                  const SizedBox(height: Space.s12),
                  Text(
                    why!,
                    style: text.bodyMedium!.copyWith(
                      color: context.fincyColors.text2,
                    ),
                  ),
                ],
                const SizedBox(height: Space.s24),
                FincyButton(
                  label: l10n.transactionsShowThose,
                  onPressed: onShow,
                ),
                const SizedBox(height: Space.s8),
                FincyButton(
                  label: l10n.transactionsClearFilters,
                  kind: FincyButtonKind.text,
                  onPressed: onClear,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The month at a glance, or the slice the filters make: what it adds up to,
/// what came in and how many payments, on the silk of the category most of it
/// went to.
class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.summary,
    required this.reading,
    required this.rows,
    required this.label,
    required this.direction,
    this.showAmount = true,
  });

  /// False on a list that only counts its rows (to review, unsure).
  final bool showAmount;

  /// Null while the totals load or could not be read.
  final MonthSummary? summary;

  /// The ledger is not settled: the totals would be half-counted, so the card
  /// says it is reading them instead (#95).
  final bool reading;

  /// The payments the card counts.
  final List<LedgerEntry> rows;

  /// What the figure counts: "Spent in December" or a filter's "Spent 1–7 Dec".
  final String label;

  /// Received view: the figure is what came in, and there is no Received
  /// column.
  final Direction? direction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final waiting = reading || summary?.settled == false;
    final s = waiting ? null : summary;
    final received = direction == Direction.credit;
    return Padding(
      padding: const EdgeInsets.only(
        left: Space.s12,
        right: Space.s12,
        top: Space.s8,
      ),
      child: SilkPanel(
        key: const ValueKey('transactions-month-card'),
        // The colours inside come from the card.
        child: Builder(
          builder: (context) {
            final ink = context.fincyColors.text;
            final text = Theme.of(context).textTheme;
            final small = text.bodySmall!.copyWith(color: ink);
            Widget fact(String name, String value, {Key? key}) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: small),
                Text(
                  value,
                  key: key,
                  style: text.titleMedium!.copyWith(color: ink),
                ),
              ],
            );
            return MorphSize(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(label, style: small),
                  const SizedBox(height: Space.s8),
                  if (!showAmount)
                    const SizedBox.shrink()
                  else if (waiting)
                    Text(
                      l10n.stateReadingTitle,
                      style: text.titleLarge!.copyWith(color: ink),
                    )
                  else if (s == null)
                    Text('—', style: text.headlineMedium!.copyWith(color: ink))
                  else
                    AmountText(
                      received ? s.income : s.spend,
                      size: AmountSize.hero,
                      color: ink,
                      alignment: AlignmentDirectional.centerStart,
                    ),
                  const SizedBox(height: Space.s12),
                  Divider(
                    height: 1,
                    color: ink.withValues(alpha: TxnTokens.onSilkLine),
                  ),
                  const SizedBox(height: Space.s12),
                  Wrap(
                    spacing: Space.s48,
                    runSpacing: Space.s8,
                    children: [
                      if (showAmount &&
                          s != null &&
                          !received &&
                          s.income.value > 0)
                        fact(
                          l10n.transactionsDirectionReceived,
                          formatRupees(s.income),
                        ),
                      fact(
                        l10n.transactionsPayments,
                        '${rows.length}',
                        key: const ValueKey('transactions-count'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
