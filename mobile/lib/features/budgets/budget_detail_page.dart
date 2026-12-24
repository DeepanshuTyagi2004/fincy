import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/morph.dart';
import '../../widgets/drag_line_chart.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_search.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../transaction/entry_display.dart';
import '../transaction/transaction_row.dart';
import '../transactions/transaction_filter.dart' show freeHistoryStartUtc;
import 'budget_data.dart';
import 'budget_providers.dart';

/// One budget day by day: what is left or over, the spend climbing towards the
/// limit, and the payments that make it up. A touch on the line shows one day.
class BudgetDetailPage extends ConsumerStatefulWidget {
  const BudgetDetailPage({super.key, this.category, this.customId});

  final String? category;
  final int? customId;

  @override
  ConsumerState<BudgetDetailPage> createState() => _BudgetDetailPageState();
}

class _BudgetDetailPageState extends ConsumerState<BudgetDetailPage> {
  /// The day picked on the line, counted from the first; null shows them all.
  int? _day;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final views = ref.watch(budgetViewsProvider);
    final view = views.value
        ?.where(
          (v) => widget.customId != null
              ? v.custom?.id == widget.customId
              : v.custom == null && v.category == widget.category,
        )
        .firstOrNull;
    final ready = !ref.watch(firstReadProvider);
    return FincyScaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.s24),
        children: [
          FincyScreenHeader(
            title: view?.name(l10n) ?? l10n.tabBudgets,
            onBack: () =>
                context.canPop() ? context.pop() : context.go(Routes.budgets),
            action: view == null
                ? null
                : FincyIconButton(
                    icon: Icons.edit_outlined,
                    label: l10n.budgetEditTitle,
                    onPressed: () => _edit(view),
                  ),
          ),
          // A state gives way to the next by fading; within one, the page
          // follows its height (a day picked on the line).
          Morph(child: _state(context, l10n, views, view, ready)),
        ],
      ),
    );
  }

  Widget _state(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<List<BudgetView>> views,
    BudgetView? view,
    bool ready,
  ) {
    if (!ready) return const ReadingState(key: ValueKey('reading'));
    if (view != null) {
      return Padding(
        key: const ValueKey('budget'),
        padding: const EdgeInsets.symmetric(horizontal: Space.screen),
        child: _body(context, view),
      );
    }
    if (views.hasError) {
      return ErrorState(
        key: const ValueKey('error'),
        title: l10n.budgetsErrorTitle,
        message: l10n.budgetsErrorMessage,
        actionLabel: l10n.budgetsErrorRetry,
        onAction: () => ref
          ..invalidate(budgetUsageProvider)
          ..invalidate(customBudgetUsageProvider),
      );
    }
    if (views.hasValue) {
      return EmptyState(
        key: const ValueKey('gone'),
        title: l10n.budgetGone,
        message: l10n.budgetGoneMessage,
        actionLabel: l10n.budgetGoneAction,
        onAction: () => context.go(Routes.budgets),
      );
    }
    return LoadingState(
      key: const ValueKey('loading'),
      message: l10n.budgetsLoading,
    );
  }

  void _edit(BudgetView view) => context.push(
    view.custom == null
        ? Routes.budgetEdit(view.category)
        : Routes.budgetNewFor(null, custom: view.custom!.id),
  );

  Widget _body(BuildContext context, BudgetView view) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final now = ref.watch(nowProvider);
    final entries = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    final all = view.payments(entries, now);
    final spent = formatRupees(view.spent);
    final limit = formatRupees(view.limit);
    final category = view.category ?? view.custom?.categories.firstOrNull;
    final dye = category == null ? null : colors.category(category).dye;

    final days = view.lastDay.difference(view.firstDay).inDays + 1;
    final passed = view.notStarted
        ? 0
        : math.min(days, view.today.difference(view.firstDay).inDays + 1);
    final perDay = List<int>.filled(passed, 0);
    for (final e in all) {
      final i = budgetDay(e.occurredAt).difference(view.firstDay).inDays;
      if (i >= 0 && i < passed) perDay[i] += e.amount.value;
    }
    DateTime dayAt(int i) => view.firstDay.add(Duration(days: i));
    var sum = 0;
    final points = [
      for (var i = 0; i < passed; i++)
        ChartPoint(
          label: shortDay(dayAt(i)),
          value: sum += perDay[i],
          amount: formatRupees(Paise(sum)),
          note: perDay[i] == 0
              ? l10n.budgetDayNothing
              : l10n.budgetDaySpent(formatRupees(Paise(perDay[i]))),
        ),
    ];

    final day = _day != null && _day! < passed ? _day : null;
    // A Free plan lists only the months it can see; the figures above count
    // every payment of the budget's own days.
    final premium = ref.watch(entitlementProvider).premium;
    final from = freeHistoryStartUtc(now);
    final visible = premium
        ? all
        : [
            for (final e in all)
              if (!e.occurredAt.isBefore(from)) e,
          ];
    final rows = day == null
        ? visible
        : [
            for (final e in visible)
              if (budgetDay(e.occurredAt) == dayAt(day)) e,
          ];
    // The graph's own figure, also where a Free plan lists fewer rows than
    // were counted: the two never disagree.
    final total = day == null
        ? all.fold(0, (sum, e) => sum + e.amount.value)
        : perDay[day];
    // Where the period ends if it goes on as it has.
    final pace = !view.isFinished && passed > 0 && view.spent.value > 0
        ? view.spent.value * days ~/ passed
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          view.period(l10n),
          style: FincyType.s.copyWith(color: colors.soft),
        ),
        const SizedBox(height: Space.s8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            formatRupees(Paise(view.remaining.value.abs())),
            key: const ValueKey('budget-remaining'),
            style: FincyType.n60.copyWith(
              color: view.isOver ? colors.danger : colors.text,
            ),
          ),
        ),
        const SizedBox(height: Space.s8),
        Text(
          view.isOver
              ? l10n.budgetDetailOver(spent, limit)
              : l10n.budgetDetailLeft(spent, limit),
          style: FincyType.p.copyWith(color: colors.soft),
        ),
        if (points.isNotEmpty) ...[
          const SizedBox(height: Space.s16),
          DragLineChart(
            key: const ValueKey('budget-graph'),
            points: points,
            slots: days,
            semanticsLabel: l10n.budgetNamed(view.name(l10n)),
            color: dye,
            limit: ChartLimit(
              value: view.limit.value,
              label: l10n.budgetLimitLine(limit),
            ),
            ticks: {
              0: shortDay(view.firstDay),
              if (passed < days && passed > 1 && passed < days - 1)
                passed - 1: l10n.budgetToday,
              if (days > 1) days - 1: DateFormat.d().format(view.lastDay),
            },
            onPicked: (i) => setState(() => _day = i),
          ),
          const SizedBox(height: Space.s8),
          Text(
            l10n.budgetTouchLine,
            textAlign: TextAlign.center,
            style: FincyType.s.copyWith(color: colors.soft),
          ),
        ],
        const SizedBox(height: Space.s24),
        SectionHeader(
          title: day == null
              ? l10n.budgetPayments(rows.length)
              : shortDay(dayAt(day)),
          total: formatRupees(Paise(total)),
          actionLabel: day == null ? null : l10n.budgetAllDays,
          onAction: day == null ? null : () => setState(() => _day = null),
        ),
        ListSearch<LedgerEntry>(
          items: rows,
          text: (e) =>
              '${e.payeeLabelText(l10n)} ${categoryLabel(l10n, e.pick)} '
              '${formatRupees(e.amount)} ${formatIstDate(e.occurredAt)}',
          builder: (context, shown) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in shown)
                TransactionRow(entry: e, now: now, swipeToSplit: false),
            ],
          ),
        ),
        if (day != null && perDay[day] == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s24),
            child: Text(
              l10n.budgetNoPaymentsDay,
              textAlign: TextAlign.center,
              style: FincyType.p.copyWith(color: colors.soft),
            ),
          ),
        if (visible.length < all.length)
          Text(
            l10n.budgetOlderHidden,
            style: FincyType.s.copyWith(color: colors.soft),
          ),
        if (pace != null) ...[
          const SizedBox(height: Space.s16),
          Text(
            l10n.budgetPace(switch (view.custom?.period) {
              BudgetPeriod.week => l10n.budgetPaceWeek,
              BudgetPeriod.dates => l10n.budgetPaceDates,
              _ => view.period(l10n),
            }, formatRupees(Paise(pace))),
            style: FincyType.p.copyWith(color: colors.text),
          ),
        ],
        const SizedBox(height: Space.s16),
        FincyButton(
          label: l10n.budgetChangeLimit,
          kind: FincyButtonKind.secondary,
          onPressed: () => _edit(view),
        ),
      ],
    );
  }
}
