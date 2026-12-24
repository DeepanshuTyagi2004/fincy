import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/habits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/morph.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../../widgets/thread_meter.dart';
import '../sorting/uncategorised_line.dart';
import 'compare_periods.dart';
import 'insights_providers.dart';
import 'pattern_rows.dart';

/// Your habits (#98): when you spend (a weekday by part-of-day grid), what
/// happens after salary day, a few plain facts and how many patterns wait. Every figure is read on this phone; nothing shows
/// before the ledger is settled (#95). Free for everyone.
class HabitsPage extends ConsumerWidget {
  const HabitsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final habits = ref.watch(habitsProvider);
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.habitsTitle),
          UncategorisedLine(period: heatmapRange(ref.watch(nowProvider))),
          Expanded(
            child: Morph(
              fill: true,
              child: habits.whenKept(
                loading: () => KeyedSubtree(
                  key: const ValueKey('loading'),

                  child: LoadingState(message: l10n.habitsLoading),
                ),
                error: (_, _) => KeyedSubtree(
                  key: const ValueKey('error'),

                  child: ErrorState(
                    title: l10n.habitsErrorTitle,
                    message: l10n.habitsErrorMessage,
                    actionLabel: l10n.homeErrorRetry,
                    onAction: () => ref.invalidate(habitsProvider),
                  ),
                ),
                data: (data) => KeyedSubtree(
                  key: ValueKey(data == null),

                  child: data == null
                      ? const ReadingState()
                      : _HabitsBody(data: data),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HabitsBody extends StatelessWidget {
  const _HabitsBody({required this.data});

  final HabitsData data;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: Space.screen,
        right: Space.screen,
        bottom: FincyContentInset.of(context) + Space.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Times(data: data),
          const SizedBox(height: Space.s32),
          _Salary(afterSalary: data.afterSalary),
          const SizedBox(height: Space.s32),
          const _Facts(),
        ],
      ),
    );
  }
}

/// How strong a heatmap cell is: 0 for no spend, else 1 to 4 by its share of
/// the busiest cell.
int heatLevel(Paise value, Paise max) => value.value == 0
    ? 0
    : (value.value * HabitsTokens.heatLevels / max.value).ceil();

/// The five dot colours of a heat level: 0 (nothing) to 4 (the strongest).
/// The month calendar lights its days with the same ones.
List<Color> heatLevelColors(FincyColors colors) => [
  colors.dmOff,
  colors.accent.withValues(alpha: HabitsTokens.level1),
  colors.accent.withValues(alpha: HabitsTokens.level2),
  colors.accent.withValues(alpha: HabitsTokens.level3),
  colors.accent,
];

/// The day's four parts, as the columns show them: six hours each, so three of
/// the engine's two-hour bands, starting at 06:00 IST.
const _parts = DayPart.values;
const _bandsPerPart = 3;

/// A rupee figure short enough for a cell: 261, 1.9k, 2.4L.
String _short(Paise amount) {
  final r = amount.value ~/ 100;
  if (r < 1000) return '$r';
  if (r < 100000) return '${(r / 1000).toStringAsFixed(1)}k';
  return '${(r / 100000).toStringAsFixed(1)}L';
}

/// "Friday 8-10pm" for the peak cell.
String _when(AppLocalizations l10n, String locale, HeatPeak peak) {
  final start = HabitsTokens.firstBandHour + peak.band * HabitsTokens.bandHours;
  return l10n.habitsPeakWhen(
    weekdayName(peak.weekday, locale, full: true),
    formatHourRange(start, start + HabitsTokens.bandHours),
  );
}

/// When the money goes: weekday by part of the day, with totals both ways. A
/// tap on a cell opens its payments over the same three months (#106).
class _Times extends ConsumerWidget {
  const _Times({required this.data});

  final HabitsData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final masked = AmountMask.of(context);
    final peak = data.peak;
    final title = SectionHeader(title: l10n.habitsHeatTitle);
    if (peak == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title,
          Text(
            l10n.habitsHeatEmpty,
            key: const ValueKey('habits-heat-empty'),
            style: FincyType.p.copyWith(color: colors.soft),
          ),
        ],
      );
    }
    final cells = [
      for (final row in data.heat)
        [
          for (var p = 0; p < _parts.length; p++)
            Paise(
              row
                  .skip(p * _bandsPerPart)
                  .take(_bandsPerPart)
                  .fold(0, (sum, v) => sum + v.value),
            ),
        ],
    ];
    final max = cells
        .expand((row) => row)
        .reduce((a, b) => a.value > b.value ? a : b);
    final dye = colors.category(peak.category).dye;
    final shades = [
      colors.surface,
      for (final a in const [
        HabitsTokens.level1,
        HabitsTokens.level2,
        HabitsTokens.level3,
      ])
        dye.withValues(alpha: a),
      dye.withValues(alpha: HabitsTokens.level3),
    ];
    final names = [
      l10n.habitsPartMorning,
      l10n.habitsPartNoon,
      l10n.habitsPartEvening,
      l10n.habitsPartNight,
    ];
    final axis = FincyType.s.copyWith(color: colors.soft);
    Widget fit(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style),
    );
    // Large text widens every column; the table then scrolls sideways.
    final growth = math.max(1.0, MediaQuery.textScalerOf(context).scale(1));
    Widget line(String label, List<Widget> middle, Widget end) => Row(
      children: [
        SizedBox(
          width: HabitsTokens.dayLabelWidth * growth,
          child: fit(label, axis),
        ),
        for (final cell in middle) Expanded(child: cell),
        SizedBox(
          width: HabitsTokens.totalWidth * growth,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: Space.s8),
            child: end,
          ),
        ),
      ],
    );
    Widget total(int paise) => Align(
      alignment: AlignmentDirectional.centerEnd,
      child: fit(
        masked ? maskedAmount : formatRupees(Paise(paise), paise: false),
        axis.copyWith(color: colors.text),
      ),
    );
    final range = heatmapRange(ref.watch(nowProvider));
    Widget cell(int day, int part) {
      final amount = cells[day][part];
      final isPeak =
          day + 1 == peak.weekday && part == peak.band ~/ _bandsPerPart;
      final box = Container(
        height: Space.minTarget,
        alignment: Alignment.center,
        margin: const EdgeInsets.all(HabitsTokens.heatGap),
        padding: const EdgeInsets.all(HabitsTokens.heatGap),
        decoration: BoxDecoration(
          color: shades[heatLevel(amount, max)],
          borderRadius: BorderRadius.circular(Radii.small),
          border: Border.all(color: isPeak ? colors.text : colors.line),
        ),
        child: amount.value == 0
            ? null
            : fit(
                masked ? maskedAmount : _short(amount),
                FincyType.s.copyWith(color: colors.text),
              ),
      );
      if (amount.value == 0) return ExcludeSemantics(child: box);
      void open() => context.push(
        periodListRoute(
          range,
          weekday: day + 1,
          insight: InsightFilters(dayPart: _parts[part]),
        ),
      );
      return Semantics(
        button: true,
        label: l10n.habitsCellSemantics(
          weekdayName(day + 1, locale, full: true),
          names[part],
          masked ? maskedAmount : formatRupees(amount),
        ),
        onTapHint: l10n.chartOpensPayments,
        onTap: open,
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('heat-${day + 1}-$part'),
          onTap: open,
          child: box,
        ),
      );
    }

    int sum(Iterable<Paise> v) => v.fold(0, (a, p) => a + p.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title,
        Text(l10n.habitsOutlined, style: axis),
        const SizedBox(height: Space.s12),
        LayoutBuilder(
          builder: (context, box) {
            final least =
                (HabitsTokens.dayLabelWidth +
                    HabitsTokens.totalWidth +
                    _parts.length * Space.minTarget) *
                growth;
            final table = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                line(
                  '',
                  [for (final n in names) Center(child: fit(n, axis))],
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Semantics(
                      label: l10n.habitsAllRounded,
                      excludeSemantics: true,
                      child: fit(l10n.habitsAll, axis),
                    ),
                  ),
                ),
                for (var d = 0; d < cells.length; d++)
                  line(weekdayName(d + 1, locale), [
                    for (var p = 0; p < _parts.length; p++) cell(d, p),
                  ], total(sum(cells[d]))),
                line(l10n.habitsAll, [
                  for (var p = 0; p < _parts.length; p++)
                    Center(
                      child: fit(
                        masked
                            ? maskedAmount
                            : _short(Paise(sum([for (final r in cells) r[p]]))),
                        axis.copyWith(color: colors.text),
                      ),
                    ),
                ], total(sum(cells.expand((r) => r)))),
              ],
            );
            if (least <= box.maxWidth) return table;
            return SingleChildScrollView(
              key: const ValueKey('habits-table-scroll'),
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: least, child: table),
            );
          },
        ),
        const SizedBox(height: Space.s16),
        Text(
          l10n.habitsPeak(
            _when(l10n, locale, peak),
            categoryLabel(l10n, peak.category).toLowerCase(),
          ),
          key: const ValueKey('habits-peak'),
          style: FincyType.p.copyWith(color: colors.text),
        ),
      ],
    );
  }
}

/// The payments of week [week] (0 to 3) after the salary credited at
/// [creditedAt]: seven IST days counted from the day of the credit.
String salaryWeekRoute(DateTime creditedAt, int week) {
  final start = istNow(creditedAt);
  final first = DateTime.utc(
    start.year,
    start.month,
    start.day + DateTime.daysPerWeek * week,
  );
  return Routes.transactionsFiltered(
    from: first,
    to: DateTime.utc(first.year, first.month, first.day + 6),
    spentOnly: true,
  );
}

/// The four weeks after the latest salary: what went in each, and its share.
class _Salary extends StatelessWidget {
  const _Salary({required this.afterSalary});

  final AfterSalary? afterSalary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final masked = AmountMask.of(context);
    final salary = afterSalary;
    String money(int paise) =>
        masked ? maskedAmount : formatRupees(Paise(paise));
    if (salary == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l10n.habitsSalaryTitle),
          Text(
            l10n.habitsSalaryEmpty,
            key: const ValueKey('habits-salary-empty'),
            style: FincyType.p.copyWith(color: colors.soft),
          ),
        ],
      );
    }
    final weeks = salary.weeks;
    final all = weeks.fold(0, (sum, w) => sum + w.value);
    final peak = weeks.fold(0, (m, w) => w.value > m ? w.value : m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.habitsSalaryTitle, total: money(all)),
        for (var w = 0; w < weeks.length; w++)
          Semantics(
            button: true,
            label: l10n.habitsWeekSemantics(w + 1, money(weeks[w].value)),
            onTapHint: l10n.chartOpensPayments,
            onTap: () =>
                context.push(salaryWeekRoute(salary.lastCycleStart, w)),
            excludeSemantics: true,
            child: InkWell(
              key: ValueKey('salary-week-${w + 1}'),
              onTap: () =>
                  context.push(salaryWeekRoute(salary.lastCycleStart, w)),
              child: Container(
                constraints: const BoxConstraints(minHeight: Space.minTarget),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: colors.line)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: HabitsTokens.totalWidth,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          l10n.habitsWeekDays(
                            w * DateTime.daysPerWeek + 1,
                            (w + 1) * DateTime.daysPerWeek,
                          ),
                          style: FincyType.body.copyWith(color: colors.text),
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: ThreadMeter(
                        value: peak == 0 ? 0 : weeks[w].value / peak,
                        color: colors.text,
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          money(weeks[w].value),
                          style: FincyType.amount.copyWith(color: colors.text),
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s8),
                    SizedBox(
                      width: HabitsTokens.dayLabelWidth,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          l10n.habitsWeekShare(
                            all == 0
                                ? 0
                                : (weeks[w].value * HabitsTokens.percent / all)
                                      .round(),
                          ),
                          style: FincyType.s.copyWith(color: colors.soft),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: Space.s12),
        Text(
          [
            l10n.habitsWeekShare(salary.firstWeekPercent),
            l10n.habitsSalaryShare(formatIstDate(salary.lastCycleStart)),
          ].join(' '),
          style: FincyType.p.copyWith(color: colors.soft),
        ),
      ],
    );
  }
}

/// What Fincy worked out, the same rows as "Your patterns" (#120), then the
/// patterns still waiting for an answer.
class _Facts extends ConsumerWidget {
  const _Facts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final waiting = [
      for (final c in ref.watch(patternsProvider).value ?? <PatternCandidate>[])
        if (c.status == PatternStatus.suggested) c,
    ].length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.habitsFacts),
        for (final card in ref.watch(habitCardsProvider))
          HabitRow(card, key: ValueKey(card.key)),
        ListRow(
          key: const ValueKey('habits-patterns'),
          title: l10n.habitsPatternsRow,
          subtitle: waiting == 0 ? l10n.habitsPatternsNone : null,
          trailing: Text(
            '$waiting',
            style: FincyType.amount.copyWith(color: context.fincyColors.text),
          ),
          chevron: true,
          onTap: () => context.push(Routes.insightsPatterns),
        ),
      ],
    );
  }
}
