import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/auth/entitlement.dart';
import '../../app/catch_up.dart';
import '../../app/refresh_actions.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/calendar_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/month_grid.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../../widgets/silk_panel.dart';
import '../sorting/sorting_providers.dart' show QuestionPeriod;
import '../sorting/uncategorised_line.dart';
import '../insights/compare_periods.dart' show firstPaymentAt;
import '../transaction/entry_display.dart';
import '../transactions/transaction_filter.dart' show freeHistoryStartUtc;
import '../../widgets/day_heading.dart';
import 'calendar_providers.dart';
import 'day_payments.dart';

/// The full-screen month calendar (#106): the month's spend and busiest day on
/// silk, then the month grid, each day with its amount and a bar in the colour
/// of its biggest payment. Swipe or use the arrows to change month; tap a day
/// to list its transactions below. Nothing shows before the ledger is settled
/// (#95). [year] and [month] pick the month it opens on and [day] the day
/// chosen in it; each falls back to the current month, and to today in the
/// current month.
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
                onPrevious: _page > 0 ? () => _go(_page - 1) : null,
                onNext: _page < lastPage ? () => _go(_page + 1) : null,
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
    required this.onPrevious,
    required this.onNext,
  });

  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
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
      return ListView(
        padding: const EdgeInsets.all(Space.s12),
        children: [
          _MonthBar(month: month, onPrevious: onPrevious, onNext: onNext),
          LockedCard(
            title: l10n.transactionsLockedTitle,
            benefit: l10n.transactionsLockedBenefit,
            onUnlock: () => context.push(Routes.paywall),
          ),
        ],
      );
    }
    return Morph(
      fill: true,
      child: ref.watch(firstReadProvider)
          ? KeyedSubtree(
              key: const ValueKey('reading'),
              child: const ReadingState(),
            )
          : ref
                .watch(monthSpendProvider(month))
                .whenKept(
                  loading: () => KeyedSubtree(
                    key: const ValueKey('loading'),
                    child: LoadingState(message: l10n.homeLoading),
                  ),
                  error: (_, _) => KeyedSubtree(
                    key: const ValueKey('error'),
                    child: ErrorState(
                      title: l10n.homeErrorTitle,
                      message: l10n.homeErrorMessage,
                      actionLabel: l10n.homeErrorRetry,
                      onAction: () => ref.invalidate(ledgerProvider),
                    ),
                  ),
                  data: (spend) => KeyedSubtree(
                    key: const ValueKey('data'),
                    child: FincyRefresh(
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
                            _MonthSilk(
                              month: month,
                              spend: spend,
                              onPrevious: onPrevious,
                              onNext: onNext,
                            ),
                            const SizedBox(height: Space.s16),
                            FincyMonthGrid(
                              month: DateTime.utc(month.year, month.month),
                              today: istNow(now),
                              days: _days(ref, spend),
                              selected: selected,
                              onSelected: onSelect,
                              hideAmounts: AmountMask.of(context),
                            ),
                            Reveal(
                              child: selected == null
                                  ? null
                                  : Padding(
                                      padding: const EdgeInsets.only(
                                        top: Space.s16,
                                      ),
                                      // Another day fades over the last one.
                                      child: Morph(
                                        child: KeyedSubtree(
                                          key: ValueKey(selected),
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: context.fincyColors.raised,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    Radii.card,
                                                  ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(
                                                Space.s16,
                                              ),
                                              child: _DayList(
                                                month: month,
                                                day: selected!,
                                                spent:
                                                    spend[selected] ??
                                                    const Paise(0),
                                                now: now,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                            if (_comparable(ref, now)) ...[
                              const SizedBox(height: Space.s16),
                              FincyButton(
                                key: const ValueKey('calendar-compare'),
                                label: l10n.calendarCompare(
                                  monthName(
                                    DateTime.utc(
                                      month.year,
                                      month.month - 1,
                                    ).month,
                                    Localizations.localeOf(context).toString(),
                                  ),
                                ),
                                kind: FincyButtonKind.secondary,
                                // A past month is a Premium comparison (#97).
                                onPressed: () => context.push(
                                  month == istYearMonth(now)
                                      ? Routes.insightsCompare
                                      : ref.read(entitlementProvider).premium
                                      ? Routes.insightsCompareOf(
                                          month.year,
                                          month.month,
                                        )
                                      : Routes.paywall,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }

  /// Whether Compare has a month to set this one against: a past month needs
  /// payments from before it, since a month the ledger does not reach is not a
  /// month of ₹0.
  bool _comparable(WidgetRef ref, DateTime now) {
    if (month == istYearMonth(now)) return true;
    final first = firstPaymentAt(ref.watch(ledgerProvider).value ?? const []);
    return first != null &&
        first.isBefore(istDayStartUtc(month.year, month.month, 1));
  }

  /// Each day's spend, with the colour of its biggest payment.
  Map<int, MonthDay> _days(WidgetRef ref, Map<int, Paise> spend) {
    final biggest = <int, LedgerEntry>{};
    for (final e in ref.watch(ledgerProvider).value ?? const <LedgerEntry>[]) {
      final ist = istNow(e.occurredAt);
      if (e.txnKind != TxnKind.spend ||
          e.excluded ||
          ist.year != month.year ||
          ist.month != month.month) {
        continue;
      }
      if (e.amount.value > (biggest[ist.day]?.amount.value ?? 0)) {
        biggest[ist.day] = e;
      }
    }
    return {
      for (final MapEntry(key: day, value: paise) in spend.entries)
        day: (
          paise: paise.value,
          pigment: switch (biggest[day]) {
            null => null,
            final e => Pigments.of(e.category),
          },
        ),
    };
  }
}

/// The month's name between the arrows.
class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final YearMonth month;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              l10n.calendarMonthTitle(
                monthName(month.month, locale),
                '${month.year}',
              ),
              style: FincyType.body.copyWith(
                color: context.fincyColors.text,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        FincyIconButton(
          icon: Icons.chevron_left_rounded,
          label: l10n.calendarPrevMonth,
          onPressed: onPrevious,
        ),
        FincyIconButton(
          icon: Icons.chevron_right_rounded,
          label: l10n.calendarNextMonth,
          onPressed: onNext,
        ),
      ],
    );
  }
}

/// The month's total and busiest day on silk.
class _MonthSilk extends StatelessWidget {
  const _MonthSilk({
    required this.month,
    required this.spend,
    required this.onPrevious,
    required this.onNext,
  });

  final YearMonth month;
  final Map<int, Paise> spend;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final total = spend.values.fold(const Paise(0), (a, b) => a + b);
    // Busiest day: the earliest of equal days; none when nothing was spent.
    var busiest = 0;
    var peak = const Paise(0);
    for (var day = 1; day <= 31; day++) {
      final amount = spend[day] ?? const Paise(0);
      if (amount.value > peak.value) {
        busiest = day;
        peak = amount;
      }
    }
    final date = busiest == 0
        ? null
        : l10n.calendarBusiestDate(
            weekdayName(
              DateTime.utc(month.year, month.month, busiest).weekday,
              locale,
            ),
            '$busiest',
            monthShort(month.month, locale),
          );
    return SilkPanel(
      child: Builder(
        builder: (context) {
          final turned = context.fincyColors;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MonthBar(month: month, onPrevious: onPrevious, onNext: onNext),
              const SizedBox(height: Space.s16),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  formatRupees(total),
                  key: const ValueKey('calendar-total'),
                  style: FincyType.n60.copyWith(color: turned.text),
                ),
              ),
              if (date != null)
                Text(
                  l10n.calendarBusiestDay(date, formatRupees(peak)),
                  style: FincyType.s.copyWith(color: turned.soft),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The chosen day: its name and spend, then its transactions.
class _DayList extends StatelessWidget {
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DayHeading(
        day: DateTime.utc(month.year, month.month, day),
        now: now,
        total: spent.value == 0 ? null : formatRupees(spent),
      ),
      const SizedBox(height: Space.s8),
      DayPayments(month: month, day: day),
    ],
  );
}
