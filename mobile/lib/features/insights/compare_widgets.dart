import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/rings_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/chart_tap.dart';
import '../../widgets/dot_arc.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/dot_meter.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/states.dart';
import 'compare_periods.dart';
import 'insights_providers.dart';

String _exact(AppLocalizations l10n, Paise amount) =>
    l10n.amountLabel(formatRupees(amount, paise: true).replaceFirst('₹', ''));

/// The settled comparison: the two dot rings around the change, the daily dot
/// columns and a meter per category. [nowLabel] and [thenLabel] name the two
/// periods; [onCategory] is told which category row was tapped.
class CompareBody extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
                : filters == null
                ? l10n.compareEmptyUnfilteredMessage
                : l10n.compareEmptyMessage,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RingCard(
          now: c.a.spend,
          then: c.b.spend,
          nowLabel: nowLabel,
          thenLabel: thenLabel,
          // Nothing spent now: the money on show is in the earlier period.
          range: c.a.spend.value == 0 && result.b.length == 1
              ? result.b.single
              : result.a,
          filters: filters,
        ),
        const SizedBox(height: Space.s16),
        _DayCard(
          now: c.a.byDay,
          then: c.b.byDay,
          start: result.a.fromUtc,
          thenStart: result.b.first.fromUtc,
          filters: filters,
        ),
        const SizedBox(height: Space.s24),
        _Categories(comparison: c, onCategory: onCategory),
      ],
    );
  }
}

class _RingCard extends StatelessWidget {
  const _RingCard({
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
    final text = Theme.of(context).textTheme;
    final percent = percentChange(now, then);
    final lit = ringLit(now, then, CompareTokens.outerDots);
    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChartTap(
            label: _spoken(l10n, percent),
            hint: l10n.chartOpensPayments,
            onTap: (_, _) =>
                context.push(periodListRoute(range, insight: filters)),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    DotArc(
                      total: CompareTokens.outerDots,
                      lit: lit,
                      teal: lit,
                      radius: CompareTokens.outerRadius,
                    ),
                    const DotArc(
                      total: CompareTokens.innerDots,
                      lit: CompareTokens.innerDots,
                      radius: CompareTokens.innerRadius,
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: CompareTokens.percentMaxWidth,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (percent == null)
                            Text(
                              l10n.compareNoEarlier,
                              textAlign: TextAlign.center,
                              style: text.bodyMedium,
                            )
                          else
                            DotMatrix.digits(
                              signedPercent(percent),
                              step: CompareTokens.percentStep,
                              radius: CompareTokens.percentRadius,
                              on: percent < 0 ? colors.accent : null,
                            ),
                          const SizedBox(height: Space.s8),
                          Text(
                            l10n.compareRingVs(thenLabel),
                            textAlign: TextAlign.center,
                            maxLines: Sizes.payeeMaxLines,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall!.copyWith(
                              color: colors.text2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.s16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Legend(
                  label: nowLabel,
                  amount: now,
                  dot: colors.accent,
                  amountColor: colors.text,
                ),
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: _Legend(
                  label: thenLabel,
                  amount: then,
                  dot: colors.dmOn,
                  amountColor: colors.text2,
                  end: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.label,
    required this.amount,
    required this.dot,
    required this.amountColor,
    this.end = false,
  });

  final String label;
  final Paise amount;
  final Color dot;
  final Color amountColor;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.circle,
                size: CompareTokens.legendDot,
                color: dot,
              ),
            ),
            const SizedBox(width: Space.s8),
            Flexible(
              child: Text(
                label,
                maxLines: Sizes.payeeMaxLines,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall!.copyWith(color: colors.text2),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatRupees(amount),
            style: text.headlineSmall!.copyWith(color: amountColor),
          ),
        ),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.now,
    required this.then,
    required this.start,
    required this.thenStart,
    required this.filters,
  });

  final List<Paise> now;
  final List<Paise> then;

  /// The first instant of the first day of [now]; day `i` opens the calendar.
  final DateTime start;

  /// The same of [then], for the days it has past the end of [now] (the whole
  /// of last month against this month so far).
  final DateTime thenStart;

  /// With a filter on, a day opens that day's filtered payments, not the
  /// unfiltered calendar.
  final InsightFilters? filters;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    const rows = CompareTokens.dayRows;
    Paise at(List<Paise> days, int i) =>
        i < days.length ? days[i] : const Paise(0);
    final columns = math.max(now.length, then.length);
    var most = 0;
    for (var i = 0; i < columns; i++) {
      most = math.max(most, math.max(at(now, i).value, at(then, i).value));
    }
    final unit = dayDotPaise(most, rows);
    // Day [i] of the period, as a day of the calendar (#106).
    void openDay(int i) {
      final first = istNow(i < now.length ? start : thenStart);
      final day = DateTime.utc(first.year, first.month, first.day + i);
      final f = filters;
      context.push(
        f == null
            ? Routes.calendarOf(day.year, day.month, day: day.day)
            : periodListRoute((
                fromUtc: istDayStartUtc(day.year, day.month, day.day),
                toUtc: istDayStartUtc(day.year, day.month, day.day + 1),
              ), insight: f),
      );
    }

    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(l10n.compareDayTitle, style: text.titleMedium),
              ),
              const SizedBox(width: Space.s12),
              Flexible(
                child: Text(
                  l10n.compareDayDot(formatRupees(Paise(unit))),
                  textAlign: TextAlign.end,
                  style: text.bodySmall!.copyWith(color: colors.text3),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s16),
          Semantics(
            container: true,
            label: l10n.compareDaySemantics,
            child: LayoutBuilder(
              builder: (context, box) {
                final width = math.max(
                  CompareTokens.dayColumnMin,
                  box.maxWidth / columns,
                );
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < columns; i++)
                        SizedBox(
                          width: width,
                          child: Semantics(
                            button: true,
                            excludeSemantics: true,
                            label: '${i + 1}',
                            hint: filters == null
                                ? l10n.chartOpensCalendar
                                : l10n.chartOpensPayments,
                            onTap: () => openDay(i),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => openDay(i),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      DotMatrix.bars(
                                        [dotsFor(at(now, i), unit, rows)],
                                        semanticsLabel: '',
                                        rows: rows,
                                        accentIndex: 0,
                                        step: CompareTokens.dayStep,
                                        radius: CompareTokens.dayRadius,
                                      ),
                                      const SizedBox(width: Space.s4),
                                      DotMatrix.bars(
                                        [dotsFor(at(then, i), unit, rows)],
                                        semanticsLabel: '',
                                        rows: rows,
                                        step: CompareTokens.dayStep,
                                        radius: CompareTokens.dayRadius,
                                        on: colors.text3,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: Space.s8),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${i + 1}',
                                      style: text.labelSmall!.copyWith(
                                        color: colors.text3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories({required this.comparison, required this.onCategory});

  final Comparison comparison;
  final ValueChanged<String> onCategory;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    Paise side(PeriodSummary s, String c) => s.byCategory[c] ?? const Paise(0);
    final deltas = comparison.categoryDeltas;
    final order = deltas.keys.toList()
      ..sort((x, y) {
        final byChange = deltas[y]!.value.abs().compareTo(
          deltas[x]!.value.abs(),
        );
        return byChange != 0 ? byChange : x.compareTo(y);
      });
    var most = 0;
    for (final c in order) {
      most = math.max(
        most,
        math.max(side(comparison.a, c).value, side(comparison.b, c).value),
      );
    }
    final unit = math.max(
      1,
      (most + CompareTokens.meterDots - 1) ~/ CompareTokens.meterDots,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(l10n.compareCategoryTitle, style: text.titleLarge),
        ),
        const SizedBox(height: Space.s8),
        for (final c in order)
          _CategoryRow(
            category: c,
            now: side(comparison.a, c),
            then: side(comparison.b, c),
            nowDots: dotsFor(
              side(comparison.a, c),
              unit,
              CompareTokens.meterDots,
            ),
            thenDots: dotsFor(
              side(comparison.b, c),
              unit,
              CompareTokens.meterDots,
            ),
            onTap: () => onCategory(c),
          ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.now,
    required this.then,
    required this.nowDots,
    required this.thenDots,
    required this.onTap,
  });

  final String category;
  final Paise now;
  final Paise then;
  final int nowDots;
  final int thenDots;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final percent = percentChange(now, then);
    final change = percent == null ? l10n.compareNew : signedPercent(percent);
    final name = categoryLabel(l10n, category);
    final nowText = formatRupees(now);
    final thenText = formatRupees(then);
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
      child: InkWell(
        key: ValueKey('compare-category-$category'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CompareTokens.rowMinHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s8),
            child: Row(
              children: [
                FincyCard(
                  radius: Radii.pill,
                  child: SizedBox.square(
                    dimension: Sizes.tile,
                    child: Icon(
                      categoryIcon(category),
                      color: colors.text,
                      size: Sizes.tileIcon,
                    ),
                  ),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleMedium,
                            ),
                          ),
                          const SizedBox(width: Space.s12),
                          Text(
                            change,
                            style: text.labelLarge!.copyWith(
                              color: percent != null && percent < 0
                                  ? colors.accent
                                  : colors.text,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.s8),
                      DotMeter(lit: nowDots, soft: thenDots),
                      const SizedBox(height: Space.s8),
                      Text(
                        l10n.compareNowThen(nowText, thenText),
                        style: text.bodySmall!.copyWith(color: colors.text2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
