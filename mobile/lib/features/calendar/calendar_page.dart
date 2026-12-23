import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/auth/entitlement.dart';
import '../../app/catch_up.dart';
import '../../app/refresh_actions.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/calendar_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../linked/linked_providers.dart';
import '../sorting/sorting_providers.dart' show QuestionPeriod;
import '../sorting/uncategorised_line.dart';
import '../transaction/transaction_row.dart';
import '../transactions/transaction_filter.dart' show freeHistoryStartUtc;
import 'calendar_providers.dart';
import 'month_grid.dart';

/// The full-screen month calendar (#106). The month grid fills the width, each
/// day showing its date, a dot lit by its spend and a compact amount. Swipe or
/// use the arrows to change month; tap a day to list its transactions below.
/// Nothing shows before the ledger is settled (#95). [year] and [month] pick
/// the month it opens on and [day] the day chosen in it; each falls back to
/// the current month, and to today in the current month.
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key, this.year, this.month, this.day});

  final int? year;
  final int? month;
  final int? day;

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

/// Whether Free cannot see [month]: it starts before the Free cutoff (#66).
bool _monthLocked(YearMonth month, DateTime now) => istDayStartUtc(
  month.year,
  month.month,
  1,
).isBefore(freeHistoryStartUtc(now));

/// The IST month [month] as a half-open period.
QuestionPeriod _monthPeriod(YearMonth month) => (
  fromUtc: istDayStartUtc(month.year, month.month, 1),
  toUtc: istDayStartUtc(month.year, month.month + 1, 1),
);

/// Months as one number, so a page index is a plain offset.
int _monthIndex(int year, int month) =>
    year * DateTime.monthsPerYear + month - 1;

class _CalendarPageState extends ConsumerState<CalendarPage> {
  late final int _first;
  late final int _opened;
  late final PageController _pages;
  late int _page = CalendarTokens.monthsBack;
  int? _selected;

  YearMonth _monthAt(int page) {
    final index = _first + page;
    return (
      year: index ~/ DateTime.monthsPerYear,
      month: index % DateTime.monthsPerYear + 1,
    );
  }

  /// The month holding [now], read each time: it rolls over while the page
  /// stays open.
  int _currentMonth(DateTime now) {
    final ist = istNow(now);
    return _monthIndex(ist.year, ist.month);
  }

  @override
  void initState() {
    super.initState();
    final now = istNow(ref.read(nowProvider));
    final current = _monthIndex(now.year, now.month);
    final opened = widget.year == null || widget.month == null
        ? current
        : _monthIndex(widget.year!, widget.month!);
    _opened = opened;
    _first = opened - CalendarTokens.monthsBack;
    _pages = PageController(initialPage: CalendarTokens.monthsBack);
    // A link day outside the opened month (31 February, 0) selects nothing.
    final days = DateUtils.getDaysInMonth(
      opened ~/ DateTime.monthsPerYear,
      opened % DateTime.monthsPerYear + 1,
    );
    final linked = widget.day;
    _selected = linked == null
        ? (opened == current ? now.day : null)
        : (linked >= 1 && linked <= days ? linked : null);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) => _pages.animateToPage(
    page,
    duration: FincyDurations.m,
    curve: FincyCurves.standard,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final shown = _monthAt(_page);
    // Months to come hold nothing: the newest page is the current month, or
    // the opened one when a link points past it.
    final current = _currentMonth(ref.watch(nowProvider));
    final lastPage = (_opened > current ? _opened : current) - _first;
    // The warning for the month on show; none where Free cannot see the month.
    final showLine =
        ref.watch(entitlementProvider).premium ||
        !_monthLocked(shown, ref.watch(nowProvider));
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.calendarTitle),
          if (showLine) UncategorisedLine(period: _monthPeriod(shown)),
          Row(
            children: [
              IconButton(
                tooltip: l10n.calendarPrevMonth,
                onPressed: _page > 0 ? () => _go(_page - 1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
                color: colors.text,
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    l10n.calendarMonthTitle(
                      monthName(shown.month, locale),
                      '${shown.year}',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.calendarNextMonth,
                onPressed: _page < lastPage ? () => _go(_page + 1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
                color: colors.text,
              ),
            ],
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: lastPage + 1,
              onPageChanged: (page) => setState(() {
                _page = page;
                final m = _monthAt(page);
                _selected =
                    _monthIndex(m.year, m.month) ==
                        _currentMonth(ref.read(nowProvider))
                    ? istNow(ref.read(nowProvider)).day
                    : null;
              }),
              itemBuilder: (context, page) => _MonthPage(
                month: _monthAt(page),
                selected: _selected,
                onSelect: (day) => setState(() => _selected = day),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One month: the grid and the chosen day's transactions, or the reading,
/// loading and error states.
class _MonthPage extends ConsumerWidget {
  const _MonthPage({
    required this.month,
    required this.selected,
    required this.onSelect,
  });

  final YearMonth month;
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    // Free sees 3 months (#66, #121): older months show the same lock card as
    // the Transactions list and none of their amounts.
    if (_monthLocked(month, now) && !ref.watch(entitlementProvider).premium) {
      return Padding(
        padding: const EdgeInsets.all(Space.s12),
        child: LockedCard(
          title: l10n.transactionsLockedTitle,
          benefit: l10n.transactionsLockedBenefit,
          onUnlock: () => context.push(Routes.paywall),
        ),
      );
    }
    if (ref.watch(firstReadProvider)) return const ReadingState();
    return ref
        .watch(monthSpendProvider(month))
        .whenKept(
          loading: () => LoadingState(message: l10n.homeLoading),
          error: (_, _) => ErrorState(
            title: l10n.homeErrorTitle,
            message: l10n.homeErrorMessage,
            actionLabel: l10n.homeErrorRetry,
            onAction: () => ref.invalidate(ledgerProvider),
          ),
          data: (spend) => FincyRefresh(
            onRefresh: () => ref.read(catchUpProvider).pull(),
            onHardRefresh: () => hardRefreshWithNote(context, ref),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                Space.s12,
                Space.s8,
                Space.s12,
                FincyContentInset.of(context) + Space.s24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MonthGrid(
                    year: month.year,
                    month: month.month,
                    spend: spend,
                    today: istNow(now),
                    detailed: true,
                    selectedDay: selected,
                    onDayTap: onSelect,
                  ),
                  if (selected != null) ...[
                    const SizedBox(height: Space.s24),
                    _DayList(
                      month: month,
                      day: selected!,
                      spent: spend[selected] ?? const Paise(0),
                      now: now,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
  }
}

/// The chosen day: its name and spend, then its transactions newest first, or
/// "No spending".
class _DayList extends ConsumerWidget {
  const _DayList({
    required this.month,
    required this.day,
    required this.spent,
    required this.now,
  });

  final YearMonth month;
  final int day;
  final Paise spent;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final from = istDayStartUtc(month.year, month.month, day);
    final to = istDayStartUtc(month.year, month.month, day + 1);
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    final linked = linkedCounts(ledger);
    final entries = [
      for (final e in withoutClubbedMembers(ledger))
        if (!e.occurredAt.isBefore(from) && e.occurredAt.isBefore(to)) e,
    ];
    final weekday = DateTime.utc(month.year, month.month, day).weekday;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  l10n.calendarDayTitle(
                    weekdayName(weekday, locale, full: true),
                    '$day',
                    monthName(month.month, locale),
                  ),
                  style: text.titleMedium,
                ),
              ),
            ),
            if (spent.value > 0) AmountText(spent, size: AmountSize.medium),
          ],
        ),
        const SizedBox(height: Space.s8),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s16),
            child: Text(
              from.isAfter(now)
                  ? l10n.calendarDayFuture
                  : l10n.calendarNoSpending,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
          )
        else
          for (final e in entries)
            TransactionRow(
              entry: e,
              now: now,
              linkedCount: linked[e.groupId],
              swipeToSplit: false,
            ),
      ],
    );
  }
}
