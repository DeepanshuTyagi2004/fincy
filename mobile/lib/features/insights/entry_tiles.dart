import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_arc.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/states.dart';
import 'habits_page.dart' show heatLevel, heatLevelColors;
import 'insights_providers.dart';

/// The three ways into the money coach (#98): the Save more card, then the
/// Compare and Your habits tiles side by side. Every figure waits for
/// the settled snapshot; during the first read they show the reading state
/// ([firstReadProvider], #95).
class EntryTiles extends ConsumerWidget {
  const EntryTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (ref.watch(firstReadProvider)) {
      return const FincyCard(
        child: SizedBox(height: Sizes.emptyCardHeight, child: ReadingState()),
      );
    }
    final compare = ref.watch(compareProvider(monthSoFarQuery));
    final save = ref.watch(savingsReportProvider);
    final heat = ref.watch(spendHeatmapProvider);
    final patterns = ref.watch(patternsProvider);
    if (compare.hasError || save.hasError || heat.hasError) {
      return FincyCard(
        child: ErrorState(
          title: l10n.insightsErrorTitle,
          message: l10n.insightsErrorMessage,
          actionLabel: l10n.homeErrorRetry,
          onAction: () => ref
            ..invalidate(compareProvider)
            ..invalidate(savingsReportProvider)
            ..invalidate(spendHeatmapProvider),
        ),
      );
    }
    final result = compare.value;
    final report = save.value;
    final cells = heat.value;
    if (result == null || report == null || cells == null) {
      return SizedBox(
        height: Sizes.emptyCardHeight,
        child: LoadingState(message: l10n.insightsLoading),
      );
    }
    // The badge is a count of questions; no number while it is not known.
    final toConfirm = patterns.value
        ?.where((p) => p.status == PatternStatus.suggested)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SaveMoreCard(report: report),
        const SizedBox(height: Space.s12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _CompareTile(
                  comparison: result.comparison,
                  now: ref.watch(nowProvider),
                ),
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: _HabitsTile(cells: cells, toConfirm: toConfirm),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SaveMoreCard extends StatelessWidget {
  const _SaveMoreCard({required this.report});

  final SavingsReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final empty = report.tips.isEmpty;
    final rate = report.savingsRate;
    final reach = report.couldReach;
    int dots(int percent) =>
        percent.clamp(0, InsightsTokens.percentMax) *
        InsightsTokens.saveRingDots ~/
        InsightsTokens.percentMax;
    return FincyCard(
      key: const ValueKey('entry-save'),
      selected: true,
      padding: FincyCard.inset,
      onTap: () => context.push(Routes.saveMore),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.insightsSaveEyebrow.toUpperCase(),
                  style: text.labelMedium!.copyWith(color: colors.accent),
                ),
                const SizedBox(height: Space.s4),
                Text(
                  empty
                      ? l10n.insightsSaveEmptyTitle
                      : l10n.insightsSaveAmount(
                          formatRupees(report.totalMonthly),
                        ),
                  style: text.headlineSmall,
                ),
                const SizedBox(height: Space.s4),
                Text(
                  empty
                      ? l10n.insightsSaveEmptyMessage
                      : l10n.insightsSaveFrom(report.tips.length),
                  style: text.bodySmall!.copyWith(color: colors.text2),
                ),
              ],
            ),
          ),
          // The ring shows a rate Fincy could work out; none without income.
          if (!empty && rate != null) ...[
            const SizedBox(width: Space.s16),
            Semantics(
              container: true,
              label: _rateLabel(l10n, rate, reach),
              excludeSemantics: true,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  DotArc(
                    total: InsightsTokens.saveRingDots,
                    lit: dots(reach ?? rate),
                    teal: dots(rate),
                    radius: InsightsTokens.saveRingRadius,
                  ),
                  if (rate >= 0)
                    Text('$rate%', style: text.titleSmall)
                  else
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${-rate}%', style: text.titleSmall),
                        Text(l10n.insightsSaveOver, style: text.labelSmall),
                      ],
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

/// The savings ring in words. A loss is money spent over what came in.
String _rateLabel(AppLocalizations l10n, int rate, int? reach) {
  if (rate >= 0) {
    return reach == null
        ? l10n.insightsSaveRateOnly(rate)
        : l10n.insightsSaveRate(rate, reach);
  }
  if (reach == null) return l10n.insightsSaveOverOnly(-rate);
  return reach < 0
      ? l10n.insightsSaveOverCut(-rate, -reach)
      : l10n.insightsSaveOverKeep(-rate, reach);
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.picture,
    required this.columns,
    required this.rows,
    required this.title,
    required this.subtitle,
    required this.route,
    this.badge,
  });

  final Widget picture;

  /// The dot grid of [picture], which fixes its shape.
  final int columns;
  final int rows;
  final String title;
  final String subtitle;
  final String route;

  /// Screen reader text for the accent dot; no dot without it.
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return FincyCard(
      padding: FincyCard.inset,
      onTap: () => context.push(route),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The picture is exactly its grid: width / columns is the pitch,
          // so it has no spare height and sits at the top of the card.
          AspectRatio(
            aspectRatio: columns / rows,
            child: ExcludeSemantics(child: picture),
          ),
          const SizedBox(height: Space.s12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(child: Text(title, style: text.titleMedium)),
              if (badge != null) ...[
                const SizedBox(width: Space.s8),
                Semantics(
                  label: badge,
                  excludeSemantics: true,
                  child: DecoratedBox(
                    key: const ValueKey('entry-badge'),
                    decoration: BoxDecoration(
                      color: colors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox.square(dimension: Sizes.badgeDot),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: Space.s4),
          Text(subtitle, style: text.bodySmall!.copyWith(color: colors.text2)),
        ],
      ),
    );
  }
}

class _CompareTile extends StatelessWidget {
  const _CompareTile({required this.comparison, required this.now});

  final Comparison comparison;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final ist = istNow(now);
    final lastMonth = DateTime.utc(ist.year, ist.month - 1);
    final month = monthShort(lastMonth.month, locale);
    final before = comparison.b.spend.value;
    final days = comparison.a.byDay;
    final recent = days.length > InsightsTokens.miniColumns
        ? days.sublist(days.length - InsightsTokens.miniColumns)
        : days;
    final String subtitle;
    if (before == 0) {
      subtitle = l10n.insightsCompareNone(month);
    } else {
      final percent =
          ((comparison.a.spend.value - before) *
                  InsightsTokens.percentMax /
                  before)
              .round();
      final sign = percent > 0 ? '+' : (percent < 0 ? '−' : '');
      subtitle = l10n.insightsCompareChange('$sign${percent.abs()}%', month);
    }
    return _Tile(
      key: const ValueKey('entry-compare'),
      columns: InsightsTokens.miniColumns,
      rows: InsightsTokens.miniRows,
      picture: CustomPaint(
        size: Size.infinite,
        painter: BarsPainter(
          values: [for (final d in recent) d.value],
          on: context.fincyColors.accent,
          off: context.fincyColors.dmOff,
        ),
      ),
      title: l10n.insightsCompareTile,
      subtitle: subtitle,
      route: Routes.insightsCompare,
    );
  }
}

class _HabitsTile extends StatelessWidget {
  const _HabitsTile({required this.cells, required this.toConfirm});

  final List<List<Paise>> cells;
  final int? toConfirm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final values = [
      for (final row in cells) [for (final c in row) c.value],
    ];
    final peak = values.fold(
      0,
      (m, row) => row.fold(m, (a, v) => v > a ? v : a),
    );
    final count = toConfirm ?? 0;
    final String subtitle;
    if (peak == 0) {
      subtitle = l10n.insightsHabitsEmpty;
    } else if (count > 0) {
      subtitle = l10n.insightsHabitsSubConfirm(count);
    } else {
      subtitle = l10n.insightsHabitsSub;
    }
    return _Tile(
      key: const ValueKey('entry-habits'),
      columns: math.max(1, values.isEmpty ? 0 : values.first.length),
      rows: math.max(1, values.length),
      picture: CustomPaint(
        size: Size.infinite,
        painter: HeatPainter(
          values: values,
          peak: peak,
          levels: heatLevelColors(colors),
        ),
      ),
      title: l10n.insightsHabitsTile,
      subtitle: subtitle,
      route: Routes.insightsHabits,
      badge: count > 0 ? l10n.insightsHabitsSubConfirm(count) : null,
    );
  }
}

/// A grid of [cols] x [rows] dots in [size]: the pitch that fits both ways,
/// starting at the top left. The tile sizes the picture to the grid, so
/// the pitch is the width over [cols].
({double step, double radius}) _grid(Size size, int cols, int rows) {
  final step = math.min(size.width / cols, size.height / rows);
  return (step: step, radius: step * InsightsTokens.dotRadiusRatio);
}

/// Day columns, tallest day full height; a day with no spend is one dim dot.
@visibleForTesting
class BarsPainter extends CustomPainter {
  const BarsPainter({
    required this.values,
    required this.on,
    required this.off,
  });

  final List<int> values;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    final peak = values.fold(0, (m, v) => v > m ? v : m);
    final g = _grid(size, InsightsTokens.miniColumns, InsightsTokens.miniRows);
    final paint = Paint();
    for (var i = 0; i < values.length; i++) {
      final lit = peak == 0
          ? 0
          : (values[i] * InsightsTokens.miniRows / peak).ceil();
      for (var r = 0; r < InsightsTokens.miniRows; r++) {
        paint.color = r < lit ? on : off;
        canvas.drawCircle(
          Offset(
            (i + .5) * g.step,
            (InsightsTokens.miniRows - r - .5) * g.step,
          ),
          g.radius,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(BarsPainter old) =>
      old.values != values || old.on != on || old.off != off;
}

/// The weekday-by-time-of-day spend as dots, stronger where more was spent.
@visibleForTesting
class HeatPainter extends CustomPainter {
  const HeatPainter({
    required this.values,
    required this.peak,
    required this.levels,
  });

  final List<List<int>> values;
  final int peak;

  /// The five colours of [heatLevelColors], the same ones Your habits and
  /// the calendar use.
  final List<Color> levels;

  @override
  void paint(Canvas canvas, Size size) {
    final rows = values.length;
    final cols = values.isEmpty ? 0 : values.first.length;
    if (rows == 0 || cols == 0) return;
    final g = _grid(size, cols, rows);
    final paint = Paint();
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < values[r].length; c++) {
        paint.color = levels[heatLevel(Paise(values[r][c]), Paise(peak))];
        canvas.drawCircle(
          Offset((c + .5) * g.step, (r + .5) * g.step),
          g.radius,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(HeatPainter old) =>
      old.values != values || old.peak != peak || old.levels != levels;
}
