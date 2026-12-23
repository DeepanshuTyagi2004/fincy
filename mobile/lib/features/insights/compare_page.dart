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
import '../../app/theme/rings_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../sorting/uncategorised_line.dart';
import 'compare_periods.dart';
import 'compare_widgets.dart';
import 'insights_providers.dart';

/// Compare (#98): this month so far against the same days of last month, or
/// against other periods (Premium), narrowed by filters. Two dot rings around
/// the change, daily dot columns and a meter per category. Every figure is
/// computed on the phone and waits for the ledger to be fully read (#95).
class ComparePage extends ConsumerStatefulWidget {
  const ComparePage({super.key});

  @override
  ConsumerState<ComparePage> createState() => _ComparePageState();
}

const _moreTab = 2;

class _ComparePageState extends ConsumerState<ComparePage> {
  int _tab = 0;
  ComparePeriod _more = ComparePeriod.average3;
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

  ComparePeriod get _period => switch (_tab) {
    0 => ComparePeriod.monthSoFar,
    1 => ComparePeriod.fullMonth,
    _ => _more,
  };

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
            ListTile(
              title: Text(label),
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
    final today = istNow(ref.read(nowProvider));
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - CompareTokens.pickerYears),
      lastDate: DateTime(today.year, today.month, today.day),
      currentDate: DateTime(today.year, today.month, today.day),
      helpText: l10n.compareCustomHelp,
    );
    if (range == null || !mounted) return;
    setState(() {
      _more = ComparePeriod.custom;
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
    final locked = _tab == _moreTab && !premium;
    final now = ref.watch(nowProvider);
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.compareTitle),
          // The past side of the tab; nothing while the locked card shows.
          if (!locked)
            UncategorisedLine(
              period: pastSide(
                compareRanges(_period, now, custom: _custom),
                now,
              ),
            ),
          Expanded(child: _scroll(l10n, locked)),
        ],
      ),
    );
  }

  Widget _scroll(AppLocalizations l10n, bool locked) {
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
            child: FincySegmented(
              keyPrefix: 'compare-tab',
              labels: [
                l10n.compareTabMonthSoFar,
                l10n.compareTabFullMonth,
                l10n.compareTabMore,
              ],
              selected: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          const SizedBox(height: Space.s16),
          if (locked)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.screen),
              child: LockedCard(
                title: l10n.compareLockedTitle,
                benefit: l10n.compareLockedBenefit,
                onUnlock: () => context.push(Routes.paywall),
                compare: (l10n.compareChipFree, l10n.compareChipPremium),
              ),
            )
          else ...[
            if (_tab == _moreTab) ...[
              _ChipRow(children: _periodChips(l10n)),
              const SizedBox(height: Space.s8),
            ],
            _ChipRow(children: _filterChips(l10n)),
            const SizedBox(height: Space.s16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.screen),
              child: _result(l10n),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _periodChips(AppLocalizations l10n) {
    Widget chip(ComparePeriod p, String label, VoidCallback onTap) => _Chip(
      key: ValueKey('compare-period-${p.name}'),
      label: label,
      selected: _more == p,
      onTap: onTap,
    );
    void choose(ComparePeriod p) => setState(() => _more = p);
    return [
      chip(
        ComparePeriod.average3,
        l10n.comparePeriodAverage3,
        () => choose(ComparePeriod.average3),
      ),
      chip(
        ComparePeriod.average6,
        l10n.comparePeriodAverage6,
        () => choose(ComparePeriod.average6),
      ),
      chip(
        ComparePeriod.lastYear,
        l10n.comparePeriodLastYear,
        () => choose(ComparePeriod.lastYear),
      ),
      chip(ComparePeriod.custom, l10n.comparePeriodCustom, _pickCustom),
    ];
  }

  List<Widget> _filterChips(AppLocalizations l10n) {
    final banks = ref.watch(compareBanksProvider);
    return [
      _Chip(
        key: const ValueKey('compare-filter-category'),
        label: _category == null
            ? l10n.compareFilterCategories
            : categoryLabel(l10n, _category!),
        selected: _category != null,
        chevron: true,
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
      _Chip(
        key: const ValueKey('compare-filter-payee'),
        label: switch (_payee) {
          null => l10n.compareFilterPayee,
          PayeeKind.person => l10n.comparePayeePeople,
          PayeeKind.shop => l10n.comparePayeeShops,
        },
        selected: _payee != null,
        chevron: true,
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
      _Chip(
        key: const ValueKey('compare-filter-bank'),
        label: _bank ?? l10n.compareFilterBank,
        selected: _bank != null,
        chevron: true,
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
      _Chip(
        key: const ValueKey('compare-filter-method'),
        label: switch (_method) {
          null => l10n.compareFilterMethod,
          PaymentMethod.upi => l10n.methodUpi,
          PaymentMethod.card => l10n.methodCard,
          PaymentMethod.other => l10n.compareMethodOther,
        },
        selected: _method != null,
        chevron: true,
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
      _Chip(
        key: const ValueKey('compare-filter-day'),
        label: switch (_day) {
          null => l10n.compareFilterDay,
          DayKind.weekday => l10n.compareDayWeekdays,
          DayKind.weekend => l10n.compareDayWeekends,
        },
        selected: _day != null,
        chevron: true,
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
      _Chip(
        key: const ValueKey('compare-filter-time'),
        label: switch (_part) {
          null => l10n.compareFilterTime,
          DayPart.morning => l10n.compareTimeMorning,
          DayPart.afternoon => l10n.compareTimeAfternoon,
          DayPart.evening => l10n.compareTimeEvening,
          DayPart.night => l10n.compareTimeNight,
        },
        selected: _part != null,
        chevron: true,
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
    Widget wait(Widget child) =>
        SizedBox(height: Sizes.emptyCardHeight, child: child);
    Widget failed(VoidCallback retry) => FincyCard(
      child: ErrorState(
        title: l10n.compareErrorTitle,
        message: l10n.insightsErrorMessage,
        actionLabel: l10n.homeErrorRetry,
        onAction: retry,
      ),
    );
    if (ref.watch(firstReadProvider)) return wait(const ReadingState());
    final query = (period: _period, custom: _custom, filters: _filters);
    return ref
        .watch(compareProvider(query))
        .whenKept(
          loading: () => wait(LoadingState(message: l10n.compareLoading)),
          error: (_, _) => failed(() => ref.invalidate(compareProvider(query))),
          data: (result) {
            final (now, then) = _labels(result);
            return CompareBody(
              result: result,
              nowLabel: now,
              thenLabel: then,
              filters: _insight,
              onCategory: (c) {
                // A row with nothing now has its money in the earlier period.
                final onlyBefore =
                    result.b.length == 1 &&
                    (result.comparison.a.byCategory[c]?.value ?? 0) == 0;
                context.push(
                  periodListRoute(
                    onlyBefore ? result.b.single : result.a,
                    category: c,
                    insight: _insight,
                  ),
                );
              },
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

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.chevron = false,
  });

  final String label;
  final bool selected;
  final bool chevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: label,
      child: FincyCard(
        radius: Radii.pill,
        selected: selected,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: Space.s16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: text.labelLarge),
              if (chevron) ...[
                const SizedBox(width: Space.s4),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: Sizes.pillIcon,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
