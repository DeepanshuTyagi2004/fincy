import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/auth/entitlement.dart';
import '../../app/catch_up.dart';
import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/refresh_actions.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/morph.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_search.dart';
import '../../widgets/list_row.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/silk_panel.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../../widgets/thread_meter.dart';
import '../profile/profile_providers.dart' show overallBudgetProvider;
import '../shell/fincy_snack.dart';
import '../profile/profile_frame.dart' show EdgeCard, besideCards;
import 'budget_data.dart';
import 'budget_providers.dart';

/// The most categories offered under the suggestion on the empty page.
const _startRows = 4;

/// The Budgets tab: what may be spent a day on a silk card, then one card per
/// budget, category and custom ones alike. Free shows a locked card where the
/// category budgets would be; budgets already made stay.
class BudgetsPage extends ConsumerWidget {
  const BudgetsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final views = ref.watch(budgetViewsProvider);
    // Spent and left are totals: none shows during the first read (#95).
    final settled = !ref.watch(firstReadProvider);
    void add() => context.push(Routes.budgetNew);

    Widget fill(Widget state) =>
        SliverFillRemaining(hasScrollBody: true, child: state);

    return FincyRefresh(
      onRefresh: () => ref.read(catchUpProvider).pull(),
      onHardRefresh: () => hardRefreshWithNote(context, ref),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // The header scrolls with the content, and stays the first sliver
          // in every state.
          SliverToBoxAdapter(
            child: FincyScreenHeader(
              root: true,
              title: l10n.tabBudgets,
              action: FincyIconButton(
                icon: Icons.add_rounded,
                label: l10n.budgetsAdd,
                onPressed: add,
              ),
            ),
          ),
          if (!settled)
            fill(const ReadingState())
          else
            views.whenKept(
              loading: () => fill(LoadingState(message: l10n.budgetsLoading)),
              error: (_, _) => fill(
                ErrorState(
                  title: l10n.budgetsErrorTitle,
                  message: l10n.budgetsErrorMessage,
                  actionLabel: l10n.budgetsErrorRetry,
                  onAction: () => ref
                    ..invalidate(budgetUsageProvider)
                    ..invalidate(customBudgetUsageProvider),
                ),
              ),
              data: (list) => list.isEmpty
                  ? SliverToBoxAdapter(child: _NoBudgets(onChoose: add))
                  : SliverToBoxAdapter(child: _BudgetList(list)),
            ),
        ],
      ),
    );
  }
}

EdgeInsets _pagePadding(BuildContext context) => EdgeInsets.only(
  left: Space.s12,
  right: Space.s12,
  bottom: FincyContentInset.of(context) + Space.s16,
);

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
    final colors = context.fincyColors;
    final suggestion = ref.watch(budgetSuggestionProvider).value;
    final premium = ref.watch(entitlementProvider).premium;
    final categories = customFirst(ref.watch(categoryOrderProvider));
    if (suggestion == null) {
      return Morph(
        child: EmptyState(
          key: const ValueKey('empty'),
          icon: Icons.track_changes_rounded,
          title: l10n.budgetsEmptyTitle,
          message: l10n.budgetsEmptyMessage,
          actionLabel: l10n.budgetsEmptyAction,
          onAction: widget.onChoose,
        ),
      );
    }
    final amount = formatRupees(suggestion.amount);
    final offer = Padding(
      key: const ValueKey('suggestion'),
      padding: _pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: besideCards([
          SilkPanel(
            child: Builder(
              builder: (context) {
                final ink = context.fincyColors.text;
                final soft = context.fincyColors.soft;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: Space.s48),
                    Text(
                      l10n.budgetsSuggestedAll,
                      style: FincyType.body.copyWith(color: ink),
                    ),
                    Semantics(
                      header: true,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          amount,
                          style: FincyType.n74.copyWith(color: ink),
                        ),
                      ),
                    ),
                    Text(
                      l10n.budgetsSuggestMonthly(
                        l10n.budgetSuggestBasis(suggestion.months),
                      ),
                      style: FincyType.p.copyWith(color: soft),
                    ),
                    const SizedBox(height: Space.s16),
                    FincyButton(
                      label: l10n.budgetSuggestSet,
                      loading: _saving,
                      onPressed: () => unawaited(_set(suggestion.amount)),
                    ),
                    const SizedBox(height: Space.s8),
                    FincyButton(
                      label: l10n.budgetSuggestOther,
                      kind: FincyButtonKind.secondary,
                      onPressed: widget.onChoose,
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: Space.s24),
          SectionHeader(title: l10n.budgetsStartOne),
          // A search looks through every category, not only the first rows.
          ListSearch<String>(
            items: categories,
            text: (c) => categoryLabel(l10n, c),
            builder: (context, shown) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c
                    in identical(shown, categories)
                        ? shown.take(_startRows)
                        : shown)
                  ListRow(
                    title: categoryLabel(l10n, c),
                    subtitle: switch (ref
                        .watch(categorySuggestionProvider(c))
                        .value) {
                      final past? => l10n.budgetsUsually(
                        formatRupees(past.amount),
                      ),
                      null => null,
                    },
                    leading: FincyAppTile.icon(categoryIcon(c), category: c),
                    chevron: premium,
                    trailing: premium
                        ? null
                        : Icon(
                            Icons.lock_outline,
                            size: Sizes.pillIcon,
                            color: colors.soft,
                            semanticLabel: l10n.budgetNewLockedHint,
                          ),
                    onTap: () => context.push(
                      premium ? Routes.budgetNewFor(c) : Routes.paywall,
                    ),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
    // The suggestion arrives after the empty state: one fades into the other.
    return Morph(child: offer);
  }
}

class _BudgetList extends ConsumerWidget {
  const _BudgetList(this.views);

  final List<BudgetView> views;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final premium = ref.watch(entitlementProvider).premium;
    final overall = views
        .where((v) => v.category == null && v.custom == null)
        .firstOrNull;
    final categories = views.where((v) => v.category != null).toList();
    final cards = [...categories, ...views.where((v) => v.custom != null)];
    final hasCustom = cards.length > categories.length;
    final left = categories.fold(0, (sum, v) => sum + v.remaining.value);
    void open(BudgetView v) => context.push(Routes.budgetDetail(v.ref));

    final list = Padding(
      padding: _pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: besideCards([
          if (overall != null)
            EdgeCard(child: _Today(overall, onOpen: () => open(overall)))
          else if (categories.isNotEmpty)
            EdgeCard(child: _Today(_sum(categories))),
          if (cards.isNotEmpty) ...[
            const SizedBox(height: Space.s24),
            SectionHeader(
              title: l10n.budgetsCount(cards.length),
              // Custom budgets overlap the category ones, so there is no
              // sum then: the month's own figure, or nothing.
              total: !hasCustom && left >= 0
                  ? l10n.budgetsLeft(formatRupees(Paise(left)))
                  : overall != null && !overall.remaining.value.isNegative
                  ? l10n.budgetsMonthLeft(formatRupees(overall.remaining))
                  : null,
            ),
            const SizedBox(height: Space.s8),
            ListSearch<BudgetView>(
              items: cards,
              text: (v) =>
                  '${v.name(l10n)} ${_amountOf(v)} ${_lineOf(l10n, v)}',
              builder: (context, shown) => _Grid(shown, onOpen: open),
            ),
          ],
          if (categories.isEmpty && !premium) ...[
            const SizedBox(height: Space.s16),
            LockedCard(
              title: l10n.budgetsLockedTitle,
              benefit: l10n.budgetsLockedBenefit,
              onUnlock: () => context.push(Routes.paywall),
            ),
          ],
          const SizedBox(height: Space.s16),
          FincyButton(
            label: l10n.budgetsAdd,
            kind: FincyButtonKind.secondary,
            onPressed: () => context.push(Routes.budgetNew),
          ),
        ]),
      ),
    );
    return MorphSize(child: list);
  }

  /// The category budgets taken together.
  BudgetView _sum(List<BudgetView> categories) => BudgetView(
    category: null,
    custom: null,
    limit: Paise(categories.fold(0, (sum, v) => sum + v.limit.value)),
    spent: Paise(categories.fold(0, (sum, v) => sum + v.spent.value)),
    firstDay: categories.first.firstDay,
    lastDay: categories.first.lastDay,
    today: categories.first.today,
  );
}

/// The silk card at the top: what may be spent a day for the rest of the
/// month, else what is left or how far over.
class _Today extends ConsumerWidget {
  const _Today(this.view, {this.onOpen});

  final BudgetView view;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final limit = formatRupees(view.limit);
    final daily = view.perDay;
    final (head, figure, body) = view.isOver
        ? (
            l10n.budgetsOverBy,
            formatRupees(Paise(-view.remaining.value)),
            l10n.budgetsOverLimit(limit),
          )
        : daily != null
        ? (
            l10n.budgetsCanSpend,
            formatRupees(daily),
            l10n.budgetsPerDayUntil(shortDay(view.lastDay), limit),
          )
        : (
            l10n.budgetsOverallTitle,
            formatRupees(view.remaining),
            l10n.budgetsLeftOf(limit),
          );
    final card = AskingCard(
      header: Text(head),
      title: figure,
      figure: AskFigure(amount: figure),
      body: body,
      minHeight: 0,
    );
    final open = onOpen;
    if (open == null) return card;
    return Semantics(
      container: true,
      button: true,
      // Spent and limit too: the card draws only what is left or a day's share.
      label:
          '${l10n.budgetsOverallTitle}, '
          '${l10n.budgetsOfLimit(formatRupees(view.spent), limit)}. '
          '$head $figure $body',
      hint: l10n.budgetOpenHint,
      excludeSemantics: true,
      onTap: open,
      child: GestureDetector(onTap: open, child: card),
    );
  }
}

/// The budgets as cards, two to a row, one at large text.
class _Grid extends StatelessWidget {
  const _Grid(this.views, {required this.onOpen});

  final List<BudgetView> views;
  final ValueChanged<BudgetView> onOpen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide =
          MediaQuery.textScalerOf(context).scale(1) < TextScaling.stackButtons;
      final width = wide ? (box.maxWidth - Space.s8) / 2 : box.maxWidth;
      return Wrap(
        spacing: Space.s8,
        runSpacing: Space.s8,
        children: [
          for (final v in views)
            SizedBox(
              width: width,
              child: _Card(v, onOpen: () => onOpen(v)),
            ),
        ],
      );
    },
  );
}

/// The figure of a budget's card: what is left, or how far over.
String _amountOf(BudgetView view) =>
    formatRupees(Paise(view.remaining.value.abs()));

/// The line under the figure.
String _lineOf(AppLocalizations l10n, BudgetView view) {
  final limit = formatRupees(view.limit);
  return [
    view.isOver ? l10n.budgetsOverOf(limit) : l10n.budgetsLeftOf(limit),
    if (view.custom != null) view.period(l10n),
  ].join(' · ');
}

class _Card extends StatelessWidget {
  const _Card(this.view, {required this.onOpen});

  final BudgetView view;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final category = view.category ?? view.custom!.categories.firstOrNull;
    final tones = category == null ? null : colors.category(category);
    final dye = tones?.dye ?? colors.text;
    final name = view.name(l10n);
    final amount = _amountOf(view);
    final of = _lineOf(l10n, view);
    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: '$name, $amount $of',
      hint: l10n.budgetOpenHint,
      onTap: onOpen,
      child: Material(
        key: ValueKey('budget-card-${view.custom?.id ?? view.category}'),
        color: view.isOver && tones != null ? tones.tint : colors.raised,
        borderRadius: BorderRadius.circular(Radii.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.card),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(Space.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      category == null
                          ? Icons.person_outline_rounded
                          : categoryIcon(category),
                      size: Sizes.tileIcon,
                      color: dye,
                    ),
                    const SizedBox(width: Space.s8),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: Sizes.payeeMaxLines,
                        overflow: TextOverflow.ellipsis,
                        style: FincyType.p.copyWith(
                          color: colors.text,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s24),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amount,
                    style: FincyType.n32.copyWith(
                      color: view.isOver ? colors.danger : colors.text,
                    ),
                  ),
                ),
                const SizedBox(height: Space.s4),
                Text(of, style: FincyType.s.copyWith(color: colors.soft)),
                const SizedBox(height: Space.s12),
                ThreadMeter(value: view.fraction, color: dye),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
