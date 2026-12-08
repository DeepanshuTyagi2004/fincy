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
import '../../widgets/dot_digits.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../shell/fincy_snack.dart';
import '../transaction/category_sheet.dart';
import '../transaction/pattern_label.dart';
import 'insights_providers.dart';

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
            Semantics(
              label: l10n.habitsHeatSemantics(_when(l10n, locale, peak)),
              child: ExcludeSemantics(
                child: _Heatmap(heat: data.heat, peak: peak),
              ),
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

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.heat, required this.peak});

  final List<List<Paise>> heat;
  final HeatPeak peak;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final max = heat
        .expand((row) => row)
        .reduce((a, b) => a.value > b.value ? a : b);
    final levels = heatLevelColors(colors);
    final axis = text.bodySmall!.copyWith(color: colors.text2);
    return Column(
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
          ExcludeSemantics(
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
        FincyCard(
          padding: shown.isEmpty ? FincyCard.inset : EdgeInsets.zero,
          child: shown.isEmpty
              ? Text(
                  l10n.habitsPatternsNone,
                  key: const ValueKey('habits-patterns-none'),
                  style: text.bodyMedium!.copyWith(color: colors.text2),
                )
              : Column(
                  children: [
                    for (final c in shown)
                      _AskRow(
                        key: ValueKey('habits-ask-${c.id}'),
                        candidate: c,
                      ),
                  ],
                ),
        ),
        const SizedBox(height: Space.s16),
      ],
    );
  }
}

/// One pattern waiting for an answer: its name and facts, Yes and Not this.
class _AskRow extends ConsumerWidget {
  const _AskRow({super.key, required this.candidate});

  final PatternCandidate candidate;

  Future<void> _answer(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(FincyEngine engine, String? category) run, {
    required bool pick,
  }) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final engine = ref.read(engineProvider);
    try {
      // A pattern with no suggested category asks for one first.
      final category = pick
          ? candidate.category ?? await showCategoryPicker(context)
          : null;
      if (pick && category == null) return;
      await run(engine, category);
    } on Object {
      showFincySnack(messenger, l10n.txnSaveFailed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final c = candidate;
    final category = c.category;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s16,
        vertical: Space.s12,
      ),
      child: Row(
        children: [
          FincyCard(
            radius: Radii.pill,
            child: SizedBox.square(
              dimension: Sizes.tile,
              child: Icon(
                categoryIcon(category ?? ''),
                size: Sizes.tileIcon,
                color: colors.text,
              ),
            ),
          ),
          const SizedBox(width: Space.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(patternTitle(l10n, c), style: text.titleMedium),
                const SizedBox(height: Space.s4),
                Text(
                  patternFacts(l10n, c),
                  style: text.bodySmall!.copyWith(color: colors.text2),
                ),
              ],
            ),
          ),
          const SizedBox(width: Space.s8),
          FincyCard(
            radius: Radii.pill,
            style: colors.litButton,
            child: SizedBox.square(
              dimension: HabitsTokens.answerSize,
              child: IconButton(
                key: const ValueKey('habits-yes'),
                tooltip: l10n.habitsYesLabel(
                  category == null ? '' : categoryLabel(l10n, category),
                ),
                icon: Icon(Icons.check_rounded, color: colors.onAccent),
                onPressed: () => _answer(
                  context,
                  ref,
                  (engine, picked) =>
                      engine.confirmPattern(c.id, category: picked!),
                  pick: true,
                ),
              ),
            ),
          ),
          const SizedBox(width: Space.s8),
          FincyCard(
            radius: Radii.pill,
            child: SizedBox.square(
              dimension: HabitsTokens.answerSize,
              child: IconButton(
                key: const ValueKey('habits-not-this'),
                tooltip: l10n.patternNotThis,
                icon: Icon(Icons.close_rounded, color: colors.text2),
                onPressed: () => _answer(
                  context,
                  ref,
                  (engine, _) => engine.dismissPattern(c.id),
                  pick: false,
                ),
              ),
            ),
          ),
        ],
      ),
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
