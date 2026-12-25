import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import 'compare_periods.dart';
import '../../widgets/fincy_badge.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/morph.dart';
import '../../widgets/share_arc.dart';
import '../../widgets/states.dart';
import '../premium/premium_gate.dart';
import '../premium/trends_data.dart';
import 'habits_page.dart' show heatLevel, heatLevelColors;
import 'insights_providers.dart';
import 'tip_copy.dart';

/// "Look closer" (mono insights): Save more, Compare, Your habits and Trends,
/// each a small picture of its own page. Every figure waits for the settled
/// snapshot; during the first read they show the reading state
/// ([firstReadProvider], #95).
class EntryTiles extends ConsumerWidget {
  const EntryTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Morph(child: _state(context, ref));
  }

  Widget _state(BuildContext context, WidgetRef ref) {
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
        key: const ValueKey('error'),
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
        key: const ValueKey('loading'),
        height: Sizes.emptyCardHeight,
        child: LoadingState(message: l10n.insightsLoading),
      );
    }
    // The badge is a count of questions; no number while it is not known.
    final toConfirm = patterns.value
        ?.where((p) => p.status == PatternStatus.suggested)
        .length;
    final cards = [
      _SaveCard(report: report),
      _CompareCard(comparison: result.comparison, now: ref.watch(nowProvider)),
      _HabitsCard(cells: cells, toConfirm: toConfirm ?? 0),
      const _TrendsCard(),
    ];
    const gap = SizedBox.square(dimension: Space.s8);
    // Two to a row, one when large text would squeeze them.
    if (MediaQuery.textScalerOf(context).scale(1) >
        InsightsTokens.glimpseStackScale) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final card in cards) ...[card, if (card != cards.last) gap],
        ],
      );
    }
    Widget pair(Widget a, Widget b) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          gap,
          Expanded(child: b),
        ],
      ),
    );
    return Column(
      children: [pair(cards[0], cards[1]), gap, pair(cards[2], cards[3])],
    );
  }
}

/// One card: its page's name, one figure and what it is, and a picture.
class _Glimpse extends StatelessWidget {
  const _Glimpse({
    super.key,
    required this.title,
    required this.line,
    required this.onTap,
    this.figure,
    this.picture,
    this.badge = 0,
    this.badgeLabel,
  });

  final String title;
  final String? figure;
  final String line;
  final Widget? picture;
  final VoidCallback onTap;
  final int badge;
  final String? badgeLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final picture = this.picture;
    final figure = this.figure;
    return Semantics(
      container: true,
      button: true,
      child: FincyCard(
        padding: const EdgeInsets.all(Space.s16),
        onTap: onTap,
        // The picture sits at the foot when its neighbour is the taller card.
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: FincyType.body.copyWith(
                          color: colors.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (badge > 0)
                      Semantics(
                        label: badgeLabel,
                        excludeSemantics: true,
                        child: FincyBadge(
                          badge,
                          key: const ValueKey('entry-badge'),
                        ),
                      ),
                    ExcludeSemantics(
                      child: Icon(
                        Icons.chevron_right_rounded,
                        color: colors.soft,
                      ),
                    ),
                  ],
                ),
                if (figure != null) ...[
                  const SizedBox(height: Space.s8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      figure,
                      style: FincyType.sized(
                        FincyType.n32,
                        InsightsTokens.glimpseNumber,
                      ).copyWith(color: colors.text),
                    ),
                  ),
                ],
                const SizedBox(height: Space.s4),
                Text(line, style: FincyType.s.copyWith(color: colors.soft)),
              ],
            ),
            if (picture != null)
              Padding(
                padding: const EdgeInsets.only(top: Space.s12),
                child: SizedBox(
                  height: InsightsTokens.glimpseChart,
                  child: picture,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SaveCard extends StatelessWidget {
  const _SaveCard({required this.report});

  final SavingsReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final empty = report.tips.isEmpty;
    final rate = report.savingsRate;
    final changes = l10n.insightsSaveChanges(report.tips.length);
    return _Glimpse(
      key: const ValueKey('entry-save'),
      title: l10n.insightsSaveEyebrow,
      figure: empty ? null : formatRupees(report.totalMonthly, paise: false),
      line: empty ? l10n.insightsSaveEmptyTitle : l10n.insightsSaveToKeep,
      onTap: () => context.push(Routes.saveMore),
      picture: empty
          ? null
          : Center(
              child: ShareArc(
                shares: [
                  for (final tip in report.tips)
                    ArcShare(
                      value: tip.monthlySaving.value,
                      color: switch (tipPick(tip)) {
                        final pick? => colors.category(pick).dye,
                        null =>
                          Pigments.plain
                              .tones(colors.brightness, colors.bg)
                              .dye,
                      },
                    ),
                ],
                caption: changes,
                semanticsLabel: rate == null
                    ? changes
                    : '$changes. ${_rateLabel(l10n, rate, report.couldReach)}',
              ),
            ),
    );
  }
}

/// The savings rate in words. A loss is money spent over what came in.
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

class _CompareCard extends StatelessWidget {
  const _CompareCard({required this.comparison, required this.now});

  final Comparison comparison;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final ist = istNow(now);
    final last = monthShort(
      DateTime.utc(ist.year, ist.month - 1).month,
      locale,
    );
    final spend = comparison.a.spend.value;
    final before = comparison.b.spend.value;
    final diff = spend - before;
    final (figure, line) = before == 0
        ? (
            formatRupees(comparison.a.spend, paise: false),
            l10n.insightsCompareNone(last),
          )
        : (
            formatRupees(Paise(diff.abs()), paise: false),
            diff < 0
                ? l10n.insightsCompareLess(last)
                : diff > 0
                ? l10n.insightsCompareMore(last)
                : l10n.insightsCompareSameAs(last),
          );
    return _Glimpse(
      key: const ValueKey('entry-compare'),
      title: l10n.insightsCompareTile,
      figure: figure,
      line: line,
      onTap: () => context.push(Routes.insightsCompare),
      picture: ExcludeSemantics(
        child: CustomPaint(
          painter: RunningPainter(
            now: _running(comparison.a.byDay),
            before: _running(comparison.b.byDay),
            ink: colors.text,
            past: colors.soft,
          ),
        ),
      ),
    );
  }

  static List<int> _running(List<Paise> days) {
    var sum = 0;
    return [for (final d in days) sum += d.value];
  }
}

/// This period's running total over the earlier one's, dashed: the Compare
/// card's picture.
@visibleForTesting
class RunningPainter extends CustomPainter {
  const RunningPainter({
    required this.now,
    required this.before,
    required this.ink,
    required this.past,
  });

  final List<int> now;
  final List<int> before;
  final Color ink;
  final Color past;

  @override
  void paint(Canvas canvas, Size size) {
    final top = [...now, ...before].fold(0, (m, v) => v > m ? v : m);
    if (top == 0) return;
    final slots = now.length > before.length ? now.length : before.length;
    Path line(List<int> values) {
      final path = Path();
      for (var i = 0; i < values.length; i++) {
        final x = slots <= 1 ? size.width : size.width * i / (slots - 1);
        final y =
            size.height -
            InsightsTokens.glimpseLine -
            (size.height - InsightsTokens.glimpseLine * 2) * values[i] / top;
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      return path;
    }

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = InsightsTokens.glimpsePastLine
      ..color = past;
    for (final metric in line(before).computeMetrics()) {
      for (
        var d = 0.0;
        d < metric.length;
        d += InsightsTokens.glimpseDash * 2
      ) {
        canvas.drawPath(
          metric.extractPath(d, d + InsightsTokens.glimpseDash),
          paint,
        );
      }
    }
    canvas.drawPath(
      line(now),
      paint
        ..strokeWidth = InsightsTokens.glimpseLine
        ..color = ink,
    );
  }

  @override
  bool shouldRepaint(RunningPainter old) =>
      old.now != now ||
      old.before != before ||
      old.ink != ink ||
      old.past != past;
}

class _HabitsCard extends StatelessWidget {
  const _HabitsCard({required this.cells, required this.toConfirm});

  final List<List<Paise>> cells;
  final int toConfirm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final values = [
      for (final row in cells) [for (final c in row) c.value],
    ];
    var peak = 0;
    var topSum = 0;
    var topDay = 0;
    for (var day = 0; day < values.length; day++) {
      var sum = 0;
      for (final v in values[day]) {
        sum += v;
        if (v > peak) peak = v;
      }
      if (sum > topSum) {
        topSum = sum;
        topDay = day;
      }
    }
    final empty = peak == 0;
    return _Glimpse(
      key: const ValueKey('entry-habits'),
      title: l10n.insightsHabitsTile,
      figure: empty
          ? null
          : l10n.insightsWeekdayPlural(
              // Rows run Monday to Sunday.
              weekdayName(topDay + 1, locale, full: true),
            ),
      line: empty ? l10n.insightsHabitsEmpty : l10n.insightsHabitsTopDay,
      badge: toConfirm,
      badgeLabel: l10n.insightsHabitsSubConfirm(toConfirm),
      onTap: () => context.push(Routes.insightsHabits),
      picture: empty
          ? null
          : ExcludeSemantics(
              child: CustomPaint(
                painter: HeatPainter(
                  values: values,
                  peak: peak,
                  levels: heatLevelColors(context.fincyColors),
                ),
              ),
            ),
    );
  }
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
    final cell = Size(size.width / cols, size.height / rows);
    final paint = Paint();
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < values[r].length; c++) {
        paint.color = levels[heatLevel(Paise(values[r][c]), Paise(peak))];
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              c * cell.width,
              r * cell.height,
              cell.width,
              cell.height,
            ).deflate(1),
            const Radius.circular(InsightsTokens.glimpseCell),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(HeatPainter old) =>
      old.values != values || old.peak != peak || old.levels != levels;
}

/// Spending month by month. Premium (#70): Free sees no figure here and taps
/// through to the paywall.
class _TrendsCard extends ConsumerWidget {
  const _TrendsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final premium = ref.watch(entitlementProvider).premium;
    final months = premium ? ref.watch(trendsProvider).value : null;
    final spends = [
      for (final m in months ?? const <MonthTotals>[]) m.spend.value,
    ];
    final usual = usualMonth(
      [
        for (final m in months?.take(months.length - 1) ?? <MonthTotals>[])
          (year: m.year, month: m.month, spend: m.spend.value),
      ],
      firstPaymentAt(
        ref.watch(ledgerProvider).value ?? const <LedgerEntry>[],
      ),
    );
    return _Glimpse(
      key: const ValueKey('entry-trends'),
      title: l10n.trendsTitle,
      figure: usual == null
          ? null
          : formatRupees(Paise(usual), paise: false),
      line: !premium
          ? l10n.insightsTrendsPremium
          : usual == null
          ? l10n.insightsTrendsSoon
          : l10n.insightsTrendsUsual,
      onTap: () =>
          PremiumGate.run(context, ref, () => context.push(Routes.trends)),
      picture: !premium
          ? Center(
              child: ExcludeSemantics(
                child: Icon(Icons.lock_outline_rounded, color: colors.soft),
              ),
            )
          : usual == null
          ? null
          : ExcludeSemantics(
              child: CustomPaint(
                painter: RunningPainter(
                  now: spends,
                  before: const [],
                  ink: colors.text,
                  past: colors.soft,
                ),
              ),
            ),
    );
  }
}
