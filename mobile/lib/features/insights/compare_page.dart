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
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/fincy_date_picker.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/morph.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../sorting/uncategorised_line.dart';
import 'compare_periods.dart';
import 'compare_widgets.dart';
import 'insights_providers.dart';

/// Compare (#98): this month so far against the same days of last month, or
/// against other periods (most Premium), narrowed by filters. Every figure is
/// computed on the phone and waits for the ledger to be fully read (#95).
class ComparePage extends ConsumerStatefulWidget {
  const ComparePage({super.key, this.month});

  /// Opens on this month against the one before it, from the Calendar; null
  /// for the usual month so far.
  final DateTime? month;

  @override
  ConsumerState<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends ConsumerState<ComparePage> {
  late ComparePeriod _period = widget.month == null
      ? ComparePeriod.monthSoFar
      : ComparePeriod.months;
  late MonthPair? _months = switch (widget.month) {
    null => null,
    final m => (a: m, b: DateTime.utc(m.year, m.month - 1)),
  };
  PeriodRange? _custom;
  String? _category;
  PayeeKind? _payee;
  String? _bank;
  PaymentMethod? _method;
  DayKind? _day;
  DayPart? _part;

  CompareFilters get _filters => (
    category: _category,
    payee: _payee,
    bank: _bank,
    method: _method,
    day: _day,
    part: _part,
  );

  /// The filters on, as the list a figure opens must apply them; null when
  /// none is.
  InsightFilters? get _insight {
    final f = _filters;
    return f == noCompareFilters ? null : engineFilters(f);
  }

  /// Opens a sheet of [options] (value, label) and applies the choice. A null
  /// value is the "all" choice.
  Future<void> _pick<T>({
    required String title,
    required List<(T?, String)> options,
    required T? current,
    required void Function(T? value) apply,
  }) async {
    final choice = await showFincyBottomSheet<(T?,)>(
      context,
      title: title,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (value, label) in options)
            ListRow(
              title: label,
              titleMaxLines: InsightsTokens.titleLines,
              selected: value == current,
              trailing: value == current
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.of(sheet).pop((value,)),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    setState(() => apply(choice.$1));
  }

  Future<void> _pickCustom() async {
    final l10n = AppLocalizations.of(context);
    final today = istDay(ref.read(nowProvider));
    final custom = _custom;
    DateTime end(PeriodRange r) =>
        istDay(r.toUtc.subtract(const Duration(microseconds: 1)));
    final range = await showFincyDateRangePicker(
      context,
      today: today,
      initial: custom == null
          ? null
          : DateTimeRange(start: istDay(custom.fromUtc), end: end(custom)),
      first: DateTime.utc(today.year - InsightsTokens.comparePickerYears),
      title: l10n.compareCustomHelp,
    );
    if (range == null || !mounted) return;
    setState(() {
      _period = ComparePeriod.custom;
      _custom = (
        fromUtc: istDayStartUtc(
          range.start.year,
          range.start.month,
          range.start.day,
        ),
        toUtc: istDayStartUtc(
          range.end.year,
          range.end.month,
          range.end.day + 1,
        ),
      );
    });
  }

  /// Asks for one month, then for the one to set it against: every month since
  /// the first payment, newest first.
  Future<void> _pickMonths() async {
    final l10n = AppLocalizations.of(context);
    final now = ref.read(nowProvider);
    final ist = istNow(now);
    final first = istNow(
      firstPaymentAt(ref.read(ledgerProvider).value ?? const []) ?? now,
    );
    final count =
        (ist.year - first.year) * DateTime.monthsPerYear +
        ist.month -
        first.month +
        1;
    // Always the month before too, so there are two to choose.
    final months = [
      for (var i = 0; i < math.max(count, 2); i++)
        DateTime.utc(ist.year, ist.month - i),
    ];
    Future<DateTime?> ask(
      String title,
      DateTime? picked, {
      DateTime? without,
    }) => showFincyBottomSheet<DateTime>(
      context,
      title: title,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final m in months)
            if (m != without)
              ListRow(
                key: ValueKey('compare-month-${m.year}-${m.month}'),
                title: _monthName(m),
                selected: m == picked,
                trailing: m == picked ? const Icon(Icons.check_rounded) : null,
                onTap: () => Navigator.of(sheet).pop(m),
              ),
        ],
      ),
    );
    final one = await ask(l10n.compareMonthFirst, _months?.a);
    if (one == null || !mounted) return;
    final two = await ask(
      l10n.compareMonthSecond(_monthName(one)),
      _months?.b,
      without: one,
    );
    if (two == null || !mounted) return;
    setState(() {
      _period = ComparePeriod.months;
      _months = monthPair(one, two);
    });
  }

  /// `November`, with the year when it is not this one (`Nov 2025`).
  String _monthName(DateTime month) {
    final locale = Localizations.localeOf(context).toString();
    return month.year == istNow(ref.read(nowProvider)).year
        ? monthName(month.month, locale)
        : monthYear(month, locale);
  }

  String _periodName(AppLocalizations l10n, ComparePeriod p) => switch (p) {
    ComparePeriod.monthSoFar => l10n.compareTabMonthSoFar,
    ComparePeriod.fullMonth => l10n.compareTabFullMonth,
    ComparePeriod.average3 => l10n.comparePeriodAverage3,
    ComparePeriod.average6 => l10n.comparePeriodAverage6,
    ComparePeriod.lastYear => l10n.comparePeriodLastYear,
    ComparePeriod.months => l10n.comparePeriodMonths,
    ComparePeriod.custom => l10n.comparePeriodCustom,
  };

  /// What a choice sets against what.
  String _periodSays(AppLocalizations l10n, ComparePeriod p) {
    final locale = Localizations.localeOf(context).toString();
    final now = ref.read(nowProvider);
    String month(PeriodRange r) => monthName(istNow(r.fromUtc).month, locale);
    if (p == ComparePeriod.custom) return l10n.comparePeriodCustomSub;
    if (p == ComparePeriod.months) {
      final picked = _months;
      return picked == null
          ? l10n.comparePeriodMonthsSub
          : l10n.comparePeriodMonthSub(
              _monthName(picked.a),
              _monthName(picked.b),
            );
    }
    final ranges = compareRanges(p, now);
    return switch (p) {
      ComparePeriod.monthSoFar => l10n.comparePeriodMonthSub(
        _range(ranges.a),
        _range(ranges.b.first),
      ),
      ComparePeriod.fullMonth => l10n.comparePeriodFullSub(
        month(ranges.b.first),
      ),
      ComparePeriod.lastYear => _range(ranges.b.first, year: true),
      _ => l10n.comparePeriodAverageSub(
        month(ranges.b.last),
        month(ranges.b.first),
      ),
    };
  }

  /// The "Compare with" sheet. A Premium choice opens the paywall on Free.
  Future<void> _pickPeriod(bool premium) async {
    final l10n = AppLocalizations.of(context);
    bool free(ComparePeriod p) =>
        p == ComparePeriod.monthSoFar || p == ComparePeriod.fullMonth;
    final choice = await showFincyBottomSheet<ComparePeriod>(
      context,
      title: l10n.comparePeriodTitle,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final p in ComparePeriod.values)
            ListRow(
              key: ValueKey('compare-period-${p.name}'),
              title: _periodName(l10n, p),
              titleMaxLines: InsightsTokens.titleLines,
              subtitle: _periodSays(l10n, p),
              selected: _period == p,
              trailing: _period == p
                  ? const Icon(Icons.check_rounded)
                  : !premium && !free(p)
                  ? Text(l10n.comparePremium)
                  : null,
              onTap: () => Navigator.of(sheet).pop(p),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    if (!premium && !free(choice)) {
      context.push(Routes.paywall);
    } else if (choice == ComparePeriod.custom) {
      await _pickCustom();
    } else if (choice == ComparePeriod.months) {
      await _pickMonths();
    } else {
      setState(() => _period = choice);
    }
  }

  String _dayName(DateTime ist, String locale, {required bool year}) =>
      DateFormat(
        year ? 'd MMM y' : 'd MMM',
        locale,
      ).format(DateTime.utc(ist.year, ist.month, ist.day));

  /// `1–8 Dec`, `28 Nov – 5 Dec` or a single day, in IST; with the year when
  /// [year] or the range crosses years.
  String _range(PeriodRange r, {bool year = false}) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final from = istNow(r.fromUtc);
    final to = istNow(r.toUtc.subtract(const Duration(microseconds: 1)));
    final withYear =
        year ||
        from.year != to.year ||
        from.year != istNow(ref.read(nowProvider)).year;
    if (from.year == to.year && from.month == to.month) {
      if (from.day == to.day) return _dayName(from, locale, year: withYear);
      final month = DateTime.utc(from.year, from.month);
      return l10n.compareRangeDays(
        '${from.day}',
        '${to.day}',
        (withYear ? DateFormat.yMMM(locale) : DateFormat.MMM(locale)).format(
          month,
        ),
      );
    }
    return l10n.compareRangeAcross(
      _dayName(from, locale, year: withYear),
      _dayName(to, locale, year: withYear),
    );
  }

  (String, String) _labels(CompareResult r) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    return switch (_period) {
      ComparePeriod.fullMonth => (
        l10n.compareSoFar(monthName(istNow(r.a.fromUtc).month, locale)),
        monthName(istNow(r.b.first.fromUtc).month, locale),
      ),
      ComparePeriod.months => (
        r.a == monthSoFarRange(ref.read(nowProvider))
            ? l10n.compareSoFar(_monthName(istNow(r.a.fromUtc)))
            : _monthName(istNow(r.a.fromUtc)),
        _monthName(istNow(r.b.first.fromUtc)),
      ),
      ComparePeriod.average3 || ComparePeriod.average6 => (
        _range(r.a),
        l10n.compareAverageLabel('${r.b.length}'),
      ),
      ComparePeriod.lastYear => (_range(r.a), _range(r.b.first, year: true)),
      _ => (_range(r.a), _range(r.b.first)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final premium = ref.watch(entitlementProvider).premium;
    // A lapsed Premium falls back to the free period.
    if (!premium && _period.index > ComparePeriod.fullMonth.index) {
      _period = ComparePeriod.monthSoFar;
    }
    final now = ref.watch(nowProvider);
    final ranges = compareRanges(
      _period,
      now,
      custom: _custom,
      months: _months,
    );
    final months = _period == ComparePeriod.months
        ? pastMonths(ranges, now)
        : null;
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.compareTitle),
          // The past side of the comparison, or both months when both are over.
          UncategorisedLine(
            period: months?.period ?? pastSide(ranges, now),
            also: months?.also,
          ),
          Expanded(child: _scroll(l10n, premium)),
        ],
      ),
    );
  }

  Widget _scroll(AppLocalizations l10n, bool premium) {
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: FincyContentInset.of(context) + Space.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.s8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.screen),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FincyChip(
                key: const ValueKey('compare-period'),
                label: _periodName(l10n, _period),
                icon: Icons.keyboard_arrow_down_rounded,
                selected: true,
                onTap: () => _pickPeriod(premium),
              ),
            ),
          ),
          const SizedBox(height: Space.s8),
          _ChipRow(children: _filterChips(l10n)),
          const SizedBox(height: Space.s16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.screen),
            child: Morph(child: _result(l10n)),
          ),
        ],
      ),
    );
  }

  List<Widget> _filterChips(AppLocalizations l10n) {
    final banks = ref.watch(compareBanksProvider);
    return [
      FincyChip(
        key: const ValueKey('compare-filter-category'),
        label: _category == null
            ? l10n.compareFilterCategories
            : categoryLabel(l10n, _category!),
        selected: _category != null,
        onTap: () => _pick<String>(
          title: l10n.compareSheetCategory,
          current: _category,
          options: [
            (null, l10n.compareFilterCategories),
            for (final c in allCategories()) (c, categoryLabel(l10n, c)),
          ],
          apply: (v) => _category = v,
        ),
      ),
      FincyChip(
        key: const ValueKey('compare-filter-payee'),
        label: switch (_payee) {
          null => l10n.compareFilterPayee,
          PayeeKind.person => l10n.comparePayeePeople,
          PayeeKind.shop => l10n.comparePayeeShops,
        },
        selected: _payee != null,
        onTap: () => _pick<PayeeKind>(
          title: l10n.compareSheetPayee,
          current: _payee,
          options: [
            (null, l10n.compareFilterPayee),
            (PayeeKind.person, l10n.comparePayeePeople),
            (PayeeKind.shop, l10n.comparePayeeShops),
          ],
          apply: (v) => _payee = v,
        ),
      ),
      FincyChip(
        key: const ValueKey('compare-filter-bank'),
        label: _bank ?? l10n.compareFilterBank,
        selected: _bank != null,
        onTap: () => _pick<String>(
          title: l10n.compareSheetBank,
          current: _bank,
          options: [
            (null, l10n.compareFilterBank),
            for (final b in banks) (b, b),
          ],
          apply: (v) => _bank = v,
        ),
      ),
      FincyChip(
        key: const ValueKey('compare-filter-method'),
        label: switch (_method) {
          null => l10n.compareFilterMethod,
          PaymentMethod.upi => l10n.methodUpi,
          PaymentMethod.card => l10n.methodCard,
          PaymentMethod.other => l10n.compareMethodOther,
        },
        selected: _method != null,
        onTap: () => _pick<PaymentMethod>(
          title: l10n.compareSheetMethod,
          current: _method,
          options: [
            (null, l10n.compareFilterMethod),
            (PaymentMethod.upi, l10n.methodUpi),
            (PaymentMethod.card, l10n.methodCard),
            (PaymentMethod.other, l10n.compareMethodOther),
          ],
          apply: (v) => _method = v,
        ),
      ),
      FincyChip(
        key: const ValueKey('compare-filter-day'),
        label: switch (_day) {
          null => l10n.compareFilterDay,
          DayKind.weekday => l10n.compareDayWeekdays,
          DayKind.weekend => l10n.compareDayWeekends,
        },
        selected: _day != null,
        onTap: () => _pick<DayKind>(
          title: l10n.compareSheetDay,
          current: _day,
          options: [
            (null, l10n.compareFilterDay),
            (DayKind.weekday, l10n.compareDayWeekdays),
            (DayKind.weekend, l10n.compareDayWeekends),
          ],
          apply: (v) => _day = v,
        ),
      ),
      FincyChip(
        key: const ValueKey('compare-filter-time'),
        label: switch (_part) {
          null => l10n.compareFilterTime,
          DayPart.morning => l10n.compareTimeMorning,
          DayPart.afternoon => l10n.compareTimeAfternoon,
          DayPart.evening => l10n.compareTimeEvening,
          DayPart.night => l10n.compareTimeNight,
        },
        selected: _part != null,
        onTap: () => _pick<DayPart>(
          title: l10n.compareSheetTime,
          current: _part,
          options: [
            (null, l10n.compareFilterTime),
            (DayPart.morning, l10n.compareTimeMorning),
            (DayPart.afternoon, l10n.compareTimeAfternoon),
            (DayPart.evening, l10n.compareTimeEvening),
            (DayPart.night, l10n.compareTimeNight),
          ],
          apply: (v) => _part = v,
        ),
      ),
    ];
  }

  Widget _result(AppLocalizations l10n) {
    Widget wait(String key, Widget child) => SizedBox(
      key: ValueKey(key),
      height: Sizes.emptyCardHeight,
      child: child,
    );
    Widget failed(VoidCallback retry) => FincyCard(
      child: ErrorState(
        title: l10n.compareErrorTitle,
        message: l10n.insightsErrorMessage,
        actionLabel: l10n.homeErrorRetry,
        onAction: retry,
      ),
    );
    if (ref.watch(firstReadProvider)) {
      return wait('reading', const ReadingState());
    }
    final query = (
      period: _period,
      custom: _custom,
      months: _months,
      filters: _filters,
    );
    return ref
        .watch(compareProvider(query))
        .whenKept(
          loading: () =>
              wait('loading', LoadingState(message: l10n.compareLoading)),
          error: (_, _) => KeyedSubtree(
            key: const ValueKey('error'),
            child: failed(() => ref.invalidate(compareProvider(query))),
          ),
          data: (result) {
            final (now, then) = _labels(result);
            return KeyedSubtree(
              key: const ValueKey('data'),
              child: CompareBody(
                result: result,
                nowLabel: now,
                thenLabel: then,
                filters: _insight,
                onCategory: (c) {
                  // A row with nothing now has its money in the earlier
                  // period, or in the months an average is made of.
                  final onlyBefore =
                      result.b.isNotEmpty &&
                      (result.comparison.a.byCategory[c]?.value ?? 0) == 0;
                  context.push(
                    periodListRoute(
                      onlyBefore ? spanOf(result.b) : result.a,
                      category: c,
                      insight: _insight,
                    ),
                  );
                },
              ),
            );
          },
        );
  }
}

/// A horizontally scrolling row of chips that starts at the screen margin.
class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: Space.screen),
    child: Row(
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const SizedBox(width: Space.s8),
          child,
        ],
      ],
    ),
  );
}
