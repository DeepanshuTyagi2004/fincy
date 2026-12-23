import 'dart:async';
import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/async_keep.dart';
import '../../app/catch_up.dart';
import '../../app/refresh_actions.dart';
import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/budgets_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/pill.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../profile/profile_providers.dart' show overallBudgetProvider;
import '../shell/fincy_snack.dart';
import 'budget_providers.dart';

/// The Budgets tab: the overall budget as a dot gauge with what is left and
/// a daily allowance, then one row per category budget with spent, limit,
/// what is left (or how far over) and a dot bar. Free shows a locked card in
/// place of the category rows.
class BudgetsPage extends ConsumerWidget {
  const BudgetsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final usage = ref.watch(budgetUsageProvider);
    // Spent and left are totals: none shows during the first read (#95).
    final settled = !ref.watch(firstReadProvider);
    final ist = istNow(ref.watch(nowProvider));
    final daysInMonth = DateUtils.getDaysInMonth(ist.year, ist.month);
    void add() => context.push(Routes.budgetNew);

    final header = Padding(
      padding: const EdgeInsetsDirectional.only(
        start: Space.screen,
        top: Space.s16,
        end: Space.screen,
      ),
      child: Entrance(
        index: 0,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(l10n.tabBudgets, style: text.headlineLarge),
                  ),
                  Text(
                    l10n.budgetsMonthProgress(
                      DateFormat.MMMM().format(ist),
                      ist.day,
                      daysInMonth,
                    ),
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.s12),
            FincyCard(
              radius: Radii.pill,
              child: IconButton(
                tooltip: l10n.budgetsAdd,
                constraints: const BoxConstraints(
                  minWidth: Space.minTarget,
                  minHeight: Space.minTarget,
                ),
                onPressed: add,
                icon: const Icon(Icons.add_rounded),
              ),
            ),
          ],
        ),
      ),
    );

    // The header scrolls with the content (prototype), so the gauge card
    // never slides under a fixed title and gets cut off. It stays the first
    // sliver in every state, so it does not replay its entrance on load.
    Widget fill(Widget state) =>
        SliverFillRemaining(hasScrollBody: true, child: state);

    return FincyRefresh(
      onRefresh: () => ref.read(catchUpProvider).pull(),
      onHardRefresh: () => hardRefreshWithNote(context, ref),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: header),
          if (!settled)
            fill(const ReadingState())
          else
            usage.whenKept(
              loading: () => fill(LoadingState(message: l10n.budgetsLoading)),
              error: (_, _) => fill(
                ErrorState(
                  title: l10n.budgetsErrorTitle,
                  message: l10n.budgetsErrorMessage,
                  actionLabel: l10n.budgetsErrorRetry,
                  onAction: () => ref.invalidate(budgetUsageProvider),
                ),
              ),
              data: (list) => list.isEmpty
                  ? fill(_NoBudgets(onChoose: add))
                  : SliverToBoxAdapter(
                      child: _BudgetList(
                        list,
                        // Today included: it is still to be spent.
                        daysLeft: daysInMonth - ist.day + 1,
                        month: ist,
                        premium: ref.watch(entitlementProvider).premium,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

/// The empty state. With enough past months it offers a suggested overall
/// budget; nothing is set without the tap.
class _NoBudgets extends ConsumerStatefulWidget {
  const _NoBudgets({required this.onChoose});

  final VoidCallback onChoose;

  @override
  ConsumerState<_NoBudgets> createState() => _NoBudgetsState();
}

class _NoBudgetsState extends ConsumerState<_NoBudgets> {
  bool _saving = false;

  Future<void> _set(Paise amount) async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await ref.read(saveBudgetProvider)(monthlyPaise: amount.value);
    } on Object {
      if (mounted) setState(() => _saving = false);
      showFincySnack(messenger, l10n.budgetNewFailed);
      return;
    }
    if (!mounted) return;
    ref
      ..invalidate(budgetUsageProvider)
      ..invalidate(overallBudgetProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final suggestion = ref.watch(budgetSuggestionProvider).value;
    if (suggestion == null) {
      return EmptyState(
        icon: Icons.track_changes_rounded,
        title: l10n.budgetsEmptyTitle,
        message: l10n.budgetsEmptyMessage,
        actionLabel: l10n.budgetsEmptyAction,
        onAction: widget.onChoose,
      );
    }
    return EmptyState(
      icon: Icons.track_changes_rounded,
      title: l10n.budgetSuggestTitle(formatRupees(suggestion.amount)),
      message: l10n.budgetSuggestBasis(suggestion.months),
      actionLabel: l10n.budgetSuggestSet,
      onAction: () => unawaited(_set(suggestion.amount)),
      secondaryLabel: l10n.budgetSuggestOther,
      onSecondary: widget.onChoose,
      busy: _saving,
    );
  }
}

class _BudgetList extends StatelessWidget {
  const _BudgetList(
    this.usage, {
    required this.daysLeft,
    required this.month,
    required this.premium,
  });

  final List<BudgetUsage> usage;

  /// An IST day of the month the budgets cover.
  final DateTime month;
  final int daysLeft;
  final bool premium;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final overall = usage.where((u) => u.category == null).firstOrNull;
    final categories = usage.where((u) => u.category != null).toList();
    final colors = context.fincyColors;
    // A budget's gauge or dot bar opens what was spent this month under it
    // (#106); the overall budget has no category.
    void open([String? category]) => context.push(
      Routes.transactionsFiltered(
        from: DateTime.utc(month.year, month.month),
        to: DateTime.utc(month.year, month.month + 1, 0),
        category: category,
        spentOnly: true,
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.screen,
        Space.s16,
        Space.screen,
        FincyContentInset.of(context) + Space.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (overall != null)
            Entrance(
              index: 1,
              child: _OverallGauge(overall, daysLeft: daysLeft, onOpen: open),
            ),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: Space.s24),
            SectionHeader(title: l10n.budgetsCategoriesTitle),
            const SizedBox(height: Space.s8),
            Entrance(
              index: 2,
              child: FincyCard(
                padding: const EdgeInsets.symmetric(horizontal: LitTokens.padX),
                child: Column(
                  children: [
                    for (var i = 0; i < categories.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: colors.line),
                      _CategoryRow(
                        categories[i],
                        onOpen: () => open(categories[i].category),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ] else if (!premium) ...[
            const SizedBox(height: Space.s16),
            Entrance(
              index: 2,
              child: LockedCard(
                title: l10n.budgetsLockedTitle,
                benefit: l10n.budgetsLockedBenefit,
                onUnlock: () => context.push(Routes.paywall),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _remaining(AppLocalizations l10n, BudgetUsage u) => u.isOver
    ? l10n.budgetsOver(formatRupees(Paise(-u.remaining.value)))
    : l10n.budgetsLeft(formatRupees(u.remaining));

String _spentOfLimit(AppLocalizations l10n, BudgetUsage u) =>
    l10n.budgetsOfLimit(formatRupees(u.spent), formatRupees(u.limit));

/// How much of [u]'s limit is used, 0 to 1.
double _fraction(BudgetUsage u) => u.isOver ? 1 : u.spent.value / u.limit.value;

class _OverallGauge extends StatelessWidget {
  const _OverallGauge(
    this.usage, {
    required this.daysLeft,
    required this.onOpen,
  });

  final BudgetUsage usage;
  final int daysLeft;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final over = usage.isOver;
    final remaining = _remaining(l10n, usage);
    final limit = formatRupees(usage.limit);
    final big = formatRupees(
      over ? Paise(-usage.remaining.value) : usage.remaining,
    );
    // Under a rupee a day is no allowance worth showing.
    final perDay = daysLeft > 0 && usage.remaining.value ~/ daysLeft >= 100
        ? l10n.budgetsPerDay(
            formatRupees(Paise(usage.remaining.value ~/ daysLeft)),
            daysLeft,
          )
        : null;
    final pill = over ? l10n.budgetsOverPill : perDay;
    return Semantics(
      container: true,
      label:
          '${l10n.budgetsOverallTitle}, ${_spentOfLimit(l10n, usage)}, '
          '$remaining',
      excludeSemantics: true,
      button: true,
      hint: l10n.chartOpensPayments,
      onTap: onOpen,
      child: FincyCard(
        onTap: onOpen,
        padding: FincyCard.inset,
        child: Column(
          children: [
            _Gauge(
              fraction: _fraction(usage),
              over: over,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    big,
                    maxLines: 1,
                    style: text.displaySmall!.copyWith(
                      color: over ? colors.error : colors.text,
                    ),
                  ),
                  Text(
                    over
                        ? l10n.budgetsOverLimit(limit)
                        : l10n.budgetsLeftOf(limit),
                    maxLines: 1,
                    style: text.bodyMedium!.copyWith(color: colors.text2),
                  ),
                ],
              ),
            ),
            if (pill != null) ...[
              const SizedBox(height: Space.s16),
              FincyPill(label: pill),
            ],
          ],
        ),
      ),
    );
  }
}

/// The half-ring of dots (prototype `dmArc()`) with [child] in its hollow.
/// The lit dots fill in on first show, at once under reduced motion.
class _Gauge extends StatelessWidget {
  const _Gauge({
    required this.fraction,
    required this.over,
    required this.child,
  });

  final double fraction;
  final bool over;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final scale = math.min(1.0, box.maxWidth / BudgetGaugeTokens.width);
        final width = BudgetGaugeTokens.width * scale;
        final height = BudgetGaugeTokens.height * scale;
        return Center(
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                ExcludeSemantics(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: fraction),
                    duration: reduced ? Duration.zero : FincyDurations.l,
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => CustomPaint(
                      size: Size(width, height),
                      painter: _GaugePainter(
                        fraction: value,
                        scale: scale,
                        off: colors.dmOff,
                        on: over ? colors.text : colors.accent,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: BudgetGaugeTokens.innerWidth * scale,
                  child: FittedBox(fit: BoxFit.scaleDown, child: child),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({
    required this.fraction,
    required this.scale,
    required this.off,
    required this.on,
  });

  final double fraction;
  final double scale;
  final Color off;
  final Color on;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final radius in BudgetGaugeTokens.radii) {
      final n = (math.pi * radius / BudgetGaugeTokens.pitch).round();
      for (var i = 0; i <= n; i++) {
        final along = i / n;
        final angle = math.pi * (1 - along);
        paint.color = fraction > 0 && along <= fraction ? on : off;
        canvas.drawCircle(
          Offset(
            (BudgetGaugeTokens.width / 2 + radius * math.cos(angle)) * scale,
            (BudgetGaugeTokens.baseline - radius * math.sin(angle)) * scale,
          ),
          BudgetGaugeTokens.dotRadius * scale,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GaugePainter old) => true;
}

/// One row of [BudgetGaugeTokens.rowDots] dots (prototype `dmRow()`).
class _DotBar extends StatelessWidget {
  const _DotBar({required this.fraction, required this.over});

  final double fraction;
  final bool over;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: fraction),
        duration: reduced ? Duration.zero : FincyDurations.l,
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => SizedBox(
          width: double.infinity,
          height: BudgetGaugeTokens.rowDotRadius * 2,
          child: CustomPaint(
            painter: _BarPainter(
              lit: (value * BudgetGaugeTokens.rowDots).round(),
              off: colors.dmOff,
              on: over ? colors.text : colors.dmOn,
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  const _BarPainter({required this.lit, required this.off, required this.on});

  final int lit;
  final Color off;
  final Color on;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final span = size.width - 2 * BudgetGaugeTokens.rowDotRadius;
    final midY = size.height / 2;
    for (var i = 0; i < BudgetGaugeTokens.rowDots; i++) {
      paint.color = i < lit ? on : off;
      canvas.drawCircle(
        Offset(
          BudgetGaugeTokens.rowDotRadius +
              span * i / (BudgetGaugeTokens.rowDots - 1),
          midY,
        ),
        BudgetGaugeTokens.rowDotRadius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => true;
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow(this.usage, {required this.onOpen});

  final BudgetUsage usage;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final name = categoryLabel(l10n, usage.category!);
    final remaining = _remaining(l10n, usage);
    final over = usage.isOver;
    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      hint: l10n.chartOpensPayments,
      onTap: onOpen,
      label: '$name, ${_spentOfLimit(l10n, usage)}, $remaining',
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, box) => Row(
                  children: [
                    FincyCard(
                      radius: Radii.pill,
                      child: SizedBox.square(
                        dimension: Sizes.tile,
                        child: Icon(
                          categoryIcon(usage.category!),
                          color:
                              categoryColor(context, usage.category!) ??
                              colors.text,
                          size: Sizes.tileIcon,
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: Sizes.payeeMaxLines,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium,
                          ),
                          Text(
                            _spentOfLimit(l10n, usage),
                            style: text.bodySmall!.copyWith(
                              color: colors.text2,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    // Sized to the amount and flush right, capped like a list
                    // row's trailing value; a loose Flexible split the row in
                    // half, so the amount floated mid-row and the name wrapped.
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                      ),
                      child: Row(
                        key: const ValueKey('budget-remaining'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (over) ...[
                            Icon(
                              Icons.error_outline_rounded,
                              size: Sizes.pillIcon,
                              color: colors.error,
                            ),
                            const SizedBox(width: Space.s4),
                          ],
                          Flexible(
                            child: Text(
                              remaining,
                              textAlign: TextAlign.end,
                              style: text.titleSmall!.copyWith(
                                color: over ? colors.error : colors.text,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BudgetGaugeTokens.rowGap),
              _DotBar(fraction: _fraction(usage), over: over),
            ],
          ),
        ),
      ),
    );
  }
}
