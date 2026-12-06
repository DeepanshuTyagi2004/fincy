import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_arc.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/list_row.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'budget_categories.dart';
import 'budget_providers.dart';

/// Dots in the overall gauge.
const int _gaugeDots = 36;

/// The Budgets tab: the overall budget as a dot gauge, then one row per
/// category budget with spent, limit and what is left (or how far over).
class BudgetsPage extends ConsumerWidget {
  const BudgetsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final usage = ref.watch(budgetUsageProvider);
    void add() => context.push(Routes.budgetNew);

    final Widget body = usage.when(
      loading: () => LoadingState(message: l10n.budgetsLoading),
      error: (_, _) => ErrorState(
        title: l10n.budgetsErrorTitle,
        message: l10n.budgetsErrorMessage,
        actionLabel: l10n.budgetsErrorRetry,
        onAction: () => ref.invalidate(budgetUsageProvider),
      ),
      data: (list) => list.isEmpty
          ? EmptyState(
              icon: Icons.track_changes_rounded,
              title: l10n.budgetsEmptyTitle,
              message: l10n.budgetsEmptyMessage,
              actionLabel: l10n.budgetsEmptyAction,
              onAction: add,
            )
          : _BudgetList(list),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: Space.screen,
            top: Space.s16,
            end: Space.s8,
          ),
          child: Entrance(
            index: 0,
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(l10n.tabBudgets, style: text.headlineLarge),
                  ),
                ),
                IconButton(
                  tooltip: l10n.budgetsAdd,
                  constraints: const BoxConstraints(
                    minWidth: Space.minTarget,
                    minHeight: Space.minTarget,
                  ),
                  onPressed: add,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}

class _BudgetList extends StatelessWidget {
  const _BudgetList(this.usage);

  final List<BudgetUsage> usage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final overall = usage.where((u) => u.category == null).firstOrNull;
    final categories = usage.where((u) => u.category != null).toList();
    return SingleChildScrollView(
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
            Entrance(index: 1, child: _OverallGauge(overall)),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: Space.s24),
            SectionHeader(title: l10n.budgetsCategoriesTitle),
            const SizedBox(height: Space.s8),
            Entrance(
              index: 2,
              child: GlassPanel(
                padding: const EdgeInsets.symmetric(horizontal: Space.s16),
                child: Column(
                  children: [
                    for (final u in categories) _CategoryRow(u),
                  ],
                ),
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

class _OverallGauge extends StatelessWidget {
  const _OverallGauge(this.usage);

  final BudgetUsage usage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final lit = usage.isOver
        ? _gaugeDots
        : usage.spent.value * _gaugeDots ~/ usage.limit.value;
    final remaining = _remaining(l10n, usage);
    return Semantics(
      container: true,
      label:
          '${l10n.budgetsOverallTitle}, ${_spentOfLimit(l10n, usage)}, '
          '$remaining',
      excludeSemantics: true,
      child: GlassPanel(
        padding: const EdgeInsets.all(Space.s24),
        child: Column(
          children: [
            DotArc(total: _gaugeDots, lit: lit, teal: usage.isOver ? 0 : lit),
            const SizedBox(height: Space.s16),
            Text(l10n.budgetsOverallTitle, style: text.titleLarge),
            Text(
              _spentOfLimit(l10n, usage),
              textAlign: TextAlign.center,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
            Text(
              remaining,
              textAlign: TextAlign.center,
              style: text.titleMedium!.copyWith(
                color: usage.isOver ? colors.error : colors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow(this.usage);

  final BudgetUsage usage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final name = budgetCategoryLabel(l10n, usage.category!);
    final remaining = _remaining(l10n, usage);
    return ListRow(
      title: name,
      subtitle: _spentOfLimit(l10n, usage),
      icon: usage.isOver
          ? Icons.warning_amber_rounded
          : Icons.track_changes_rounded,
      semanticsLabel: '$name, ${_spentOfLimit(l10n, usage)}, $remaining',
      trailing: Text(
        remaining,
        textAlign: TextAlign.end,
        style: Theme.of(context).textTheme.titleSmall!.copyWith(
          color: usage.isOver ? colors.error : colors.text,
        ),
      ),
    );
  }
}
