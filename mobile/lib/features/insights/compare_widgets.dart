import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/number_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/chart_tap.dart';
import '../../widgets/drag_line_chart.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/reveal.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../../widgets/thread_meter.dart';
import 'compare_periods.dart';
import 'insights_providers.dart';

String _exact(AppLocalizations l10n, Paise amount) =>
    l10n.amountLabel(formatRupees(amount).replaceFirst('₹', ''));

/// The settled comparison: the two totals, this period's running total over
/// the earlier one's, and each category's two sides. [nowLabel] and
/// [thenLabel] name the periods; [onCategory] is told which row was tapped.
class CompareBody extends StatefulWidget {
  const CompareBody({
    super.key,
    required this.result,
    required this.nowLabel,
    required this.thenLabel,
    required this.onCategory,
    this.filters,
  });

  final CompareResult result;

  /// The filters the figures were computed with; every tap carries them.
  final InsightFilters? filters;
  final String nowLabel;
  final String thenLabel;
  final ValueChanged<String> onCategory;

  @override
  State<CompareBody> createState() => _CompareBodyState();
}

class _CompareBodyState extends State<CompareBody> {
  /// The day picked on the chart, from 0.
  int? _day;

  @override
  void didUpdateWidget(CompareBody old) {
    super.didUpdateWidget(old);
    if (old.result.a != widget.result.a) _day = null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = widget.result;
    final c = result.comparison;
    final noMonth = result.b.isEmpty;
    if (noMonth || (c.a.spend.value == 0 && c.b.spend.value == 0)) {
      return FincyCard(
        child: SizedBox(
          height: Sizes.emptyCardHeight,
          child: EmptyState(
            icon: Icons.compare_arrows_rounded,
            title: l10n.compareEmptyTitle,
            message: noMonth
                ? l10n.compareAverageShortMessage
                : widget.filters == null
                ? l10n.compareEmptyUnfilteredMessage
                : l10n.compareEmptyMessage,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Totals(
          now: c.a.spend,
          then: c.b.spend,
          nowLabel: widget.nowLabel,
          thenLabel: widget.thenLabel,
          // Nothing spent now: the money on show is in the earlier period.
          range: c.a.spend.value == 0 && result.b.length == 1
              ? result.b.single
              : result.a,
          filters: widget.filters,
        ),
        const SizedBox(height: Space.s16),
        _chart(c.a.byDay, c.b.byDay),
        const SizedBox(height: Space.s24),
        _Categories(
          comparison: c,
          labels: _barLabels(),
          onCategory: widget.onCategory,
        ),
      ],
    );
  }

  /// The months beside the bars when the two sides are one month each (their
  /// years for one month of two years), else "Now" and "Before".
  (String, String) _barLabels() {
    final l10n = AppLocalizations.of(context);
    final result = widget.result;
    final locale = Localizations.localeOf(context).toString();
    final now = istNow(result.a.fromUtc);
    final then = istNow(result.b.first.fromUtc);
    if (result.b.length != 1 || now.day != 1 || then.day != 1) {
      return (l10n.compareNowBar, l10n.compareThenBar);
    }
    return now.month == then.month
        ? ('${now.year}', '${then.year}')
        : (monthShort(now.month, locale), monthShort(then.month, locale));
  }

  Widget _chart(List<Paise> now, List<Paise> then) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final result = widget.result;
    final columns = math.max(now.length, then.length);
    // Day [i] of the period, or of the earlier one for the days past its end.
    DateTime dayOf(int i) {
      final first = istNow(
        i < now.length ? result.a.fromUtc : result.b.first.fromUtc,
      );
      return DateTime.utc(first.year, first.month, first.day + i);
    }

    String says(DateTime day) => DateFormat('d MMM', locale).format(day);
    List<int> running(List<Paise> days, int length) {
      var sum = 0;
      return [
        for (var i = 0; i < length; i++)
          sum += i < days.length ? days[i].value : 0,
      ];
    }

    // Days past a period's end stay at its total, so each can be picked.
    final totals = running(now, columns);
    final before = running(then, columns);
    final start = istNow(result.b.first.fromUtc);
    // The same day of the earlier period (its last, once it is over); an
    // average has no days of its own.
    String saysThen(int i) {
      if (result.b.length > 1) return widget.thenLabel;
      final day = DateTime.utc(
        start.year,
        start.month,
        start.day + math.min(i, then.length - 1),
      );
      return day.year == istNow(result.a.fromUtc).year
          ? says(day)
          : DateFormat('d MMM y', locale).format(day);
    }

    final picked = _day == null ? null : math.min(_day!, columns - 1);
    void openDay(int i) {
      final day = dayOf(i);
      final f = widget.filters;
      context.push(
        f == null
            ? Routes.calendarOf(day.year, day.month, day: day.day)
            : periodListRoute((
                fromUtc: istDayStartUtc(day.year, day.month, day.day),
                toUtc: istDayStartUtc(day.year, day.month, day.day + 1),
              ), insight: f),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DragLineChart(
          semanticsLabel: l10n.compareChartLabel,
          points: [
            for (var i = 0; i < columns; i++)
              ChartPoint(
                label: says(dayOf(i)),
                value: totals[i],
                amount: formatRupees(Paise(totals[i])),
              ),
          ],
          past: [
            for (var i = 0; i < columns; i++)
              ChartPoint(
                label: saysThen(i),
                value: before[i],
                amount: formatRupees(Paise(before[i])),
              ),
          ],
          // Every week, and always the last day.
          ticks: {
            for (
              var i = 0;
              i < columns - 1 - InsightsTokens.waveTickClear;
              i += InsightsTokens.waveTickStep
            )
              i: '${dayOf(i).day}',
            columns - 1: '${dayOf(columns - 1).day}',
          },
          onPicked: (i) => setState(() => _day = i),
        ),
        Reveal(
          child: picked == null
              ? null
              : ListRow(
                  key: const ValueKey('compare-day'),
                  title: l10n.compareSeeDay(says(dayOf(picked))),
                  subtitle: widget.filters == null
                      ? l10n.chartOpensCalendar
                      : l10n.chartOpensPayments,
                  chevron: true,
                  onTap: () => openDay(picked),
                ),
        ),
      ],
    );
  }
}

/// This period's total beside the earlier one's, with the difference in words.
/// A tap opens the payments of the period on show (#106).
class _Totals extends StatelessWidget {
  const _Totals({
    required this.now,
    required this.then,
    required this.nowLabel,
    required this.thenLabel,
    required this.range,
    required this.filters,
  });

  final PeriodRange range;
  final InsightFilters? filters;
  final Paise now;
  final Paise then;
  final String nowLabel;
  final String thenLabel;

  String _spoken(AppLocalizations l10n, int? percent) {
    final nowText = _exact(l10n, now);
    final thenText = _exact(l10n, then);
    if (percent == null) return l10n.compareRingNoThen(nowText);
    if (percent == 0) return l10n.compareRingSame(nowText, thenText);
    return percent > 0
        ? l10n.compareRingUp(nowText, '$percent', thenText)
        : l10n.compareRingDown(nowText, '${-percent}', thenText);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final percent = percentChange(now, then);
    final diff = now.value - then.value;
    Widget side(String label, Paise amount, Color ink) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: FincyType.s.copyWith(color: colors.soft)),
          const SizedBox(height: Space.s8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatRupees(amount),
              style: FincyType.n32.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
    final says = percent == null
        ? l10n.compareNoEarlier
        : diff == 0
        ? l10n.compareSameNow
        : diff < 0
        ? l10n.compareLessNow(formatRupees(Paise(-diff)))
        : l10n.compareMoreNow(formatRupees(Paise(diff)));
    return ChartTap(
      label: _spoken(l10n, percent),
      hint: l10n.chartOpensPayments,
      onTap: (_, _) => context.push(periodListRoute(range, insight: filters)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              side(nowLabel, now, colors.text),
              const SizedBox(width: Space.s16),
              side(thenLabel, then, colors.soft),
            ],
          ),
          const SizedBox(height: Space.s12),
          Text(says, style: FincyType.p.copyWith(color: colors.text)),
        ],
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories({
    required this.comparison,
    required this.labels,
    required this.onCategory,
  });

  final Comparison comparison;
  final (String, String) labels;
  final ValueChanged<String> onCategory;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Paise side(PeriodSummary s, String c) => s.byCategory[c] ?? const Paise(0);
    final deltas = comparison.categoryDeltas;
    final order = deltas.keys.toList()
      ..sort((x, y) {
        final byChange = deltas[y]!.value.abs().compareTo(
          deltas[x]!.value.abs(),
        );
        return byChange != 0 ? byChange : x.compareTo(y);
      });
    var most = 1;
    for (final c in order) {
      most = math.max(
        most,
        math.max(side(comparison.a, c).value, side(comparison.b, c).value),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.compareCategoryTitle),
        for (final (i, c) in order.indexed) ...[
          if (i > 0) const Divider(height: 1),
          _CategoryRow(
            labels: labels,
            category: c,
            now: side(comparison.a, c),
            then: side(comparison.b, c),
            most: most,
            onTap: () => onCategory(c),
          ),
        ],
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.labels,
    required this.category,
    required this.now,
    required this.then,
    required this.most,
    required this.onTap,
  });

  final String category;
  final Paise now;
  final Paise then;

  /// The largest side of any category, which fills a whole thread.
  final int most;
  final VoidCallback onTap;
  final (String, String) labels;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final percent = percentChange(now, then);
    final change = percent == null ? l10n.compareNew : signedPercent(percent);
    final name = categoryLabel(l10n, category);
    Widget bar(String label, Paise amount, Color color) {
      final month = Text(
        label,
        style: FincyType.s.copyWith(color: colors.soft),
      );
      final figure = Text(
        formatRupees(amount),
        style: FincyType.s.copyWith(color: colors.text),
      );
      final thread = ThreadMeter(
        value: amount.value / most,
        color: color,
        height: MeterTokens.bar,
      );
      return Padding(
        padding: const EdgeInsets.only(top: Space.s8),
        // Big text has no room beside the bar: the words go over it.
        child: stackButtons(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Space.s4,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: Space.s12,
                    children: [month, figure],
                  ),
                  thread,
                ],
              )
            : Row(
                spacing: Space.s12,
                children: [
                  SizedBox(width: MeterTokens.barLabel, child: month),
                  Expanded(child: thread),
                  // One width, so every bar has the same length to fill.
                  SizedBox(
                    width: MeterTokens.barAmount,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: figure,
                    ),
                  ),
                ],
              ),
      );
    }

    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: l10n.compareRowSemantics(
        name,
        change,
        _exact(l10n, now),
        _exact(l10n, then),
      ),
      onTap: onTap,
      child: InkWell(
        key: ValueKey('compare-category-$category'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: Space.s12,
                children: [
                  Text(
                    name,
                    style: FincyType.body.copyWith(
                      color: colors.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(change, style: FincyType.s.copyWith(color: colors.soft)),
                ],
              ),
              bar(labels.$1, now, colors.category(category).dye),
              bar(labels.$2, then, colors.faint),
            ],
          ),
        ),
      ),
    );
  }
}
