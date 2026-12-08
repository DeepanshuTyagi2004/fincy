import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/habits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/chart_tap.dart';
import '../../widgets/dot_digits.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../transaction/pattern_label.dart';
import 'insights_providers.dart';
import 'pattern_rows.dart';

/// Your habits (#98): when you spend (a weekday by time-of-day heatmap), what
/// happens after salary day, the patterns waiting for an answer and a few
/// plain habit tiles. Every figure is read on this phone; nothing shows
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
          Expanded(
            child: habits.when(
              loading: () => LoadingState(message: l10n.habitsLoading),
              error: (_, _) => ErrorState(
                title: l10n.habitsErrorTitle,
                message: l10n.habitsErrorMessage,
                actionLabel: l10n.homeErrorRetry,
                onAction: () => ref.invalidate(habitsProvider),
              ),
              data: (data) =>
                  data == null ? const ReadingState() : _HabitsBody(data: data),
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
          _HeatCard(data: data),
          const SizedBox(height: Space.s16),
          _SalaryCard(afterSalary: data.afterSalary),
          const SizedBox(height: Space.s16),
          const _PatternsBlock(),
          _Tiles(data: data),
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

class _HeatCard extends StatelessWidget {
  const _HeatCard({required this.data});

  final HabitsData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final peak = data.peak;
    final label = text.bodySmall!.copyWith(color: colors.text2);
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
                child: Semantics(
                  header: true,
                  child: Text(l10n.habitsHeatTitle, style: text.titleLarge),
                ),
              ),
              Text(l10n.habitsHeatRange, style: label),
            ],
          ),
          const SizedBox(height: Space.s16),
          if (peak == null)
            Text(
              l10n.habitsHeatEmpty,
              key: const ValueKey('habits-heat-empty'),
              style: text.bodyMedium!.copyWith(color: colors.text2),
            )
          else ...[
            _Heatmap(
              heat: data.heat,
              peak: peak,
              label: l10n.habitsHeatSemantics(_when(l10n, locale, peak)),
            ),
            const SizedBox(height: Space.s16),
            FincyCard(
              key: const ValueKey('habits-peak'),
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s16,
                vertical: Space.s12,
              ),
              selected: true,
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: HabitsTokens.peakDot,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Text(
                      l10n.habitsPeak(
                        _when(l10n, locale, peak),
                        categoryLabel(l10n, peak.category).toLowerCase(),
                      ),
                      style: text.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Friday 8-10pm" for the peak cell.
String _when(AppLocalizations l10n, String locale, HeatPeak peak) {
  final start = HabitsTokens.firstBandHour + peak.band * HabitsTokens.bandHours;
  return l10n.habitsPeakWhen(
    weekdayName(peak.weekday, locale, full: true),
    formatHourRange(start, start + HabitsTokens.bandHours),
  );
}

/// The weekday by time-of-day dots. A tap opens the payments of the cell it
/// lands on over the same three months (#106); a screen reader gets the peak.
class _Heatmap extends ConsumerWidget {
  const _Heatmap({required this.heat, required this.peak, required this.label});

  final List<List<Paise>> heat;
  final HeatPeak peak;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final max = heat
        .expand((row) => row)
        .reduce((a, b) => a.value > b.value ? a : b);
    final levels = heatLevelColors(colors);
    final axis = text.bodySmall!.copyWith(color: colors.text2);
    final grid = Column(
      children: [
        for (var d = 0; d < heat.length; d++) ...[
          Row(
            children: [
              SizedBox(
                width: HabitsTokens.dayLabelWidth,
                child: Text(
                  weekdayName(d + 1, locale),
                  style: axis,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                ),
              ),
              for (var b = 0; b < heat[d].length; b++)
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: HabitsTokens.heatDotMax,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(HabitsTokens.heatGap),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: levels[heatLevel(heat[d][b], max)],
                              boxShadow: d + 1 == peak.weekday && b == peak.band
                                  ? [
                                      BoxShadow(
                                        color: colors.accent,
                                        blurRadius: Space.s12,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
    final now = ref.watch(nowProvider);
    final today = istNow(now);
    final since = istNow(istMonthStartUtc(now, monthsBack: heatmapMonthsBack));
    // Dot columns share the width left of the weekday labels.
    double dotsLeft(Size size) =>
        HabitsTokens.dayLabelWidth +
        (size.width - HabitsTokens.dayLabelWidth) *
            (peak.band + .5) /
            HabitsTokens.heatCols;
    return Column(
      children: [
        ChartTap(
          label: label,
          hint: l10n.chartOpensPayments,
          semanticAt: (size) => Offset(
            dotsLeft(size),
            size.height * (peak.weekday - .5) / HabitsTokens.heatRows,
          ),
          onTap: (p, size) => context.push(
            Routes.transactionsFiltered(
              from: DateTime.utc(since.year, since.month),
              to: DateTime.utc(today.year, today.month, today.day),
              weekday: slotOf(p.dy, size.height, HabitsTokens.heatRows) + 1,
              band: slotOf(
                p.dx - HabitsTokens.dayLabelWidth,
                size.width - HabitsTokens.dayLabelWidth,
                HabitsTokens.heatCols,
              ),
              spentOnly: true,
            ),
          ),
          child: grid,
        ),
        const SizedBox(height: Space.s4),
        Padding(
          padding: const EdgeInsets.only(left: HabitsTokens.dayLabelWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.habitsAxisMorning, style: axis),
              Text(l10n.habitsAxisNoon, style: axis),
              Text(l10n.habitsAxisEvening, style: axis),
              Text(l10n.habitsAxisMidnight, style: axis),
            ],
          ),
        ),
      ],
    );
  }
}

class _SalaryCard extends StatelessWidget {
  const _SalaryCard({required this.afterSalary});

  final AfterSalary? afterSalary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final salary = afterSalary;
    final title = Semantics(
      header: true,
      child: Text(l10n.habitsSalaryTitle, style: text.titleLarge),
    );
    if (salary == null) {
      return FincyCard(
        padding: FincyCard.inset,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title,
            const SizedBox(height: Space.s8),
            Text(
              l10n.habitsSalaryEmpty,
              key: const ValueKey('habits-salary-empty'),
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
          ],
        ),
      );
    }
    final peak = salary.weeks.fold(0, (m, w) => w.value > m ? w.value : m);
    final weeks = [
      for (var w = 0; w < salary.weeks.length; w++)
        l10n.habitsWeekSemantics(w + 1, formatRupees(salary.weeks[w])),
    ].join(', ');
    return FincyCard(
      padding: FincyCard.inset,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                const SizedBox(height: Space.s12),
                Semantics(
                  label: l10n.habitsSalarySemantics(
                    salary.firstWeekPercent,
                    weeks,
                  ),
                  child: ExcludeSemantics(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Flexible(
                          child: DotDigits(
                            '${salary.firstWeekPercent}',
                            on: colors.accent,
                          ),
                        ),
                        const SizedBox(width: Space.s4),
                        Text('%', style: text.titleMedium),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Space.s8),
                Text(
                  l10n.habitsSalaryShare,
                  style: text.bodyMedium!.copyWith(color: colors.text2),
                ),
              ],
            ),
          ),
          const SizedBox(width: Space.s16),
          ChartTap(
            label: weeks,
            hint: l10n.chartOpensPayments,
            semanticAt: (_) => Offset.zero,
            onTap: (p, size) {
              final w = slotOf(p.dx, size.width, salary.weeks.length);
              final start = istNow(salary.lastCycleStart);
              final first = DateTime.utc(
                start.year,
                start.month,
                start.day + 7 * w,
              );
              context.push(
                Routes.transactionsFiltered(
                  from: first,
                  to: DateTime.utc(first.year, first.month, first.day + 6),
                  spentOnly: true,
                ),
              );
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var w = 0; w < salary.weeks.length; w++) ...[
                  if (w > 0) const SizedBox(width: Space.s8),
                  Column(
                    children: [
                      DotMatrix.bars(
                        [_lit(salary.weeks[w].value, peak)],
                        semanticsLabel: '',
                        rows: HabitsTokens.weekRows,
                        cols: HabitsTokens.weekCols,
                        accentIndex: w == 0 ? 0 : -1,
                        step: HabitsTokens.weekStep,
                        radius: HabitsTokens.weekRadius,
                      ),
                      const SizedBox(height: Space.s4),
                      Text(
                        l10n.habitsWeekLabel(w + 1),
                        style: text.labelSmall!.copyWith(color: colors.text2),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dots lit in a week column: its share of the biggest week, at least one.
int _lit(int value, int peak) => value == 0
    ? 0
    : (value * HabitsTokens.weekRows / peak).ceil().clamp(
        1,
        HabitsTokens.weekRows,
      );

/// The patterns that wait for an answer, at most five, then View all.
class _PatternsBlock extends ConsumerWidget {
  const _PatternsBlock();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final asks = [
      for (final c in ref.watch(patternsProvider).value ?? <PatternCandidate>[])
        if (c.status == PatternStatus.suggested) c,
    ];
    final shown = asks.take(HabitsTokens.patternCap).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l10n.patternsTitle,
          actionLabel: l10n.habitsPatternsViewAll,
          onAction: () => context.push(Routes.insightsPatterns),
        ),
        const SizedBox(height: Space.s12),
        if (shown.isEmpty)
          FincyCard(
            padding: FincyCard.inset,
            child: Text(
              l10n.habitsPatternsNone,
              key: const ValueKey('habits-patterns-none'),
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
          )
        else
          PatternCardStack(
            cards: [
              for (final c in shown)
                PatternAskCard(
                  key: ValueKey('habits-ask-${c.id}'),
                  candidate: c,
                ),
            ],
          ),
        const SizedBox(height: Space.s16),
      ],
    );
  }
}

/// A habit tile: a bar of dots, the figure and a plain note.
class _Tile {
  const _Tile(this.lit, this.value, this.note);

  final int lit;
  final String value;
  final String note;
}

class _Tiles extends ConsumerWidget {
  const _Tiles({required this.data});

  final HabitsData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final tiles = <_Tile>[
      for (final c in ref.watch(patternsProvider).value ?? <PatternCandidate>[])
        if (c.status == PatternStatus.insight &&
            (c.kind == PatternKind.foodDelivery ||
                c.kind == PatternKind.quickCommerce))
          _foodTile(l10n, c),
      if (data.biggestDay case final day?)
        _Tile(
          day.percent ~/ (HabitsTokens.percent ~/ HabitsTokens.tileDots),
          weekdayName(day.weekday, locale, full: true),
          l10n.habitsBiggestDayNote(day.percent),
        ),
      if (data.medianPayment case final median?)
        _Tile(
          HabitsTokens.tileDots ~/ 2,
          formatRupees(median),
          l10n.habitsMedianNote,
        ),
      if (data.peoplePercent case final people?)
        _Tile(
          people ~/ (HabitsTokens.percent ~/ HabitsTokens.tileDots),
          l10n.habitsPeopleValue(people),
          l10n.habitsPeopleNote,
        ),
    ];
    return Wrap(
      spacing: Space.s12,
      runSpacing: Space.s12,
      children: [
        for (final t in tiles)
          LayoutBuilder(
            builder: (context, box) => SizedBox(
              width: (box.maxWidth - Space.s12) / 2,
              child: _TileCard(tile: t),
            ),
          ),
      ],
    );
  }

  _Tile _foodTile(AppLocalizations l10n, PatternCandidate c) {
    final tenths = c.facts['perWeekX10'] ?? 0;
    final perWeek = tenths % HabitsTokens.tileDots == 0
        ? '${tenths ~/ HabitsTokens.tileDots}'
        : (tenths / HabitsTokens.tileDots).toStringAsFixed(1);
    return _Tile(
      tenths ~/ HabitsTokens.tileDots * 2,
      l10n.habitsPerWeek(perWeek),
      patternTitle(l10n, c),
    );
  }
}

class _TileCard extends StatelessWidget {
  const _TileCard({required this.tile});

  final _Tile tile;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return FincyCard(
      padding: const EdgeInsets.all(Space.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: DotMatrix.bars(
              [
                for (var k = 0; k < HabitsTokens.tileDots; k++)
                  if (k < tile.lit.clamp(0, HabitsTokens.tileDots)) 1 else 0,
              ],
              semanticsLabel: '',
              rows: 1,
              step: HabitsTokens.tileStep,
              radius: HabitsTokens.tileRadius,
            ),
          ),
          const SizedBox(height: Space.s12),
          Text(tile.value, style: text.titleLarge),
          const SizedBox(height: Space.s8),
          Text(tile.note, style: text.bodySmall!.copyWith(color: colors.text2)),
        ],
      ),
    );
  }
}
