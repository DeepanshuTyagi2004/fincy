import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../widgets/reveal.dart';
import '../../widgets/amount_calc.dart';
import '../../widgets/amount_calculator.dart';
import '../../widgets/amount_pad.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../profile/profile_providers.dart' show overallBudgetProvider;
import '../shell/fincy_snack.dart';
import 'budget_data.dart';
import 'budget_providers.dart';

/// The chips offer the current limit and this much either side, in paise.
const _nudgePaise = 200000;

/// Changes the monthly limit of [category] (null for the overall budget), or
/// removes it. Saving a category budget is Premium; removing needs no plan.
class BudgetEditPage extends ConsumerStatefulWidget {
  const BudgetEditPage({super.key, this.category});

  final String? category;

  @override
  ConsumerState<BudgetEditPage> createState() => _BudgetEditPageState();
}

class _BudgetEditPageState extends ConsumerState<BudgetEditPage> {
  AmountCalc? _calc;
  bool _failed = false;
  bool _saving = false;
  bool _padOpen = false;

  void _leave() =>
      context.canPop() ? context.pop() : context.go(Routes.budgets);

  void _refresh() => ref
    ..invalidate(budgetUsageProvider)
    ..invalidate(overallBudgetProvider);

  void _set(AmountCalc calc) => setState(() {
    _calc = calc;
    _failed = false;
  });

  AmountCalc _start(int paise) =>
      AmountCalc(initialPaise: paise, maxPaise: maxBudgetPaise);

  Future<void> _save(int paise) async {
    // The plan can lapse while the form is open: check again before writing.
    if (widget.category != null && !ref.read(entitlementProvider).premium) {
      context.push(Routes.paywall);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final saved = AppLocalizations.of(context).budgetSaved;
    setState(() {
      _failed = false;
      _saving = true;
    });
    try {
      await ref.read(saveBudgetProvider)(
        category: widget.category,
        monthlyPaise: paise,
      );
    } on Object {
      if (mounted) {
        setState(() {
          _failed = true;
          _saving = false;
        });
      }
      return;
    }
    if (!mounted) return;
    _refresh();
    showFincySnack(messenger, saved);
    _leave();
  }

  Future<void> _remove(String name) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.budgetRemoveTitle(name),
      goes: l10n.budgetRemoveGoes,
      stays: l10n.budgetRemoveStays,
      permanent: false,
      confirmLabel: l10n.budgetRemoveConfirm,
      cancelLabel: l10n.budgetKeep,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(saveBudgetProvider)(
        category: widget.category,
        monthlyPaise: 0,
      );
    } on Object {
      if (mounted) setState(() => _saving = false);
      showFincySnack(messenger, l10n.budgetRemoveFailed);
      return;
    }
    if (!mounted) return;
    _refresh();
    showFincySnack(messenger, l10n.budgetRemoved);
    // The page under this one showed the budget that is gone.
    context.go(Routes.budgets);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final category = widget.category;
    final name = category == null
        ? l10n.budgetsOverallTitle
        : categoryLabel(l10n, category);
    final usage = ref
        .watch(budgetUsageProvider)
        .value
        ?.where((u) => u.category == category)
        .firstOrNull;
    final calc = _calc ??= usage == null ? null : _start(usage.limit.value);
    final read = ref.watch(budgetUsageProvider);
    final view = usage == null
        ? null
        : BudgetView.monthly(usage, budgetDay(ref.watch(nowProvider)));
    final paise = calc?.paise;
    final typed = paise ?? view?.limit.value ?? 0;

    return FincyScaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.s24),
        children: [
          FincyScreenHeader(title: l10n.budgetNamed(name), onBack: _leave),
          // Loading, gone or the form: one fades into the other.
          Morph(
            child: view == null || calc == null
                ? read.hasError && !read.hasValue
                      ? ErrorState(
                          key: const ValueKey('error'),
                          title: l10n.budgetsErrorTitle,
                          message: l10n.budgetsErrorMessage,
                          actionLabel: l10n.budgetsErrorRetry,
                          onAction: () => ref.invalidate(budgetUsageProvider),
                        )
                      : read.hasValue
                      ? EmptyState(
                          key: const ValueKey('gone'),
                          title: l10n.budgetGone,
                          message: l10n.budgetGoneMessage,
                          actionLabel: l10n.budgetGoneAction,
                          onAction: () => context.go(Routes.budgets),
                        )
                      : LoadingState(
                          key: const ValueKey('loading'),
                          message: l10n.budgetsLoading,
                        )
                : Padding(
                    key: const ValueKey('form'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.screen,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.budgetNewAmountLabel,
                          textAlign: TextAlign.center,
                          style: FincyType.s.copyWith(color: colors.soft),
                        ),
                        // The pad waits for a tap: there is an amount already
                        // (#244).
                        InkWell(
                          key: const ValueKey('budget-amount'),
                          onTap: () => setState(() => _padOpen = true),
                          child: AmountReadout(calc: calc),
                        ),
                        Reveal(
                          child: _padOpen
                              ? null
                              : Center(
                                  child: FincyIconButton(
                                    key: const ValueKey('budget-amount-edit'),
                                    icon: Icons.edit_outlined,
                                    label: l10n.splitChangeAmount,
                                    onPressed: () =>
                                        setState(() => _padOpen = true),
                                  ),
                                ),
                        ),
                        const SizedBox(height: Space.s12),
                        Text(
                          _means(l10n, view, typed),
                          textAlign: TextAlign.center,
                          style: FincyType.p.copyWith(color: colors.soft),
                        ),
                        const SizedBox(height: Space.s16),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: Space.s8,
                          runSpacing: Space.s8,
                          children: [
                            for (final paise in [
                              view.limit.value - _nudgePaise,
                              view.limit.value,
                              view.limit.value + _nudgePaise,
                            ])
                              if (paise > 0 && paise <= maxBudgetPaise)
                                FincyChip(
                                  label: formatRupees(Paise(paise)),
                                  category: category,
                                  single: true,
                                  selected: typed == paise,
                                  onTap: () => _set(_start(paise)),
                                ),
                          ],
                        ),
                        Reveal(
                          child: _padOpen
                              ? Padding(
                                  padding: const EdgeInsets.only(
                                    top: Space.s16,
                                  ),
                                  child: AmountPad(
                                    key: const ValueKey('budget-pad'),
                                    onKey: (key) => _set(calc.press(key)),
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(height: Space.s16),
                        Reveal(
                          child: _failed
                              ? Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: Space.s8,
                                  ),
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      l10n.budgetNewFailed,
                                      textAlign: TextAlign.center,
                                      style: FincyType.s.copyWith(
                                        color: colors.danger,
                                      ),
                                    ),
                                  ),
                                )
                              : null,
                        ),
                        FincyButton(
                          label: l10n.budgetNewSave,
                          onPressed: paise == null ? null : () => _save(paise),
                          loading: _saving,
                        ),
                        const SizedBox(height: Space.s8),
                        FincyButton(
                          label: l10n.budgetRemove,
                          kind: FincyButtonKind.destructive,
                          onPressed: _saving ? null : () => _remove(name),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// What a limit of [limit] leaves of this month.
  String _means(AppLocalizations l10n, BudgetView view, int limit) {
    final left = limit - view.spent.value;
    if (left < 0) return l10n.budgetMeansOver(formatRupees(Paise(-left)));
    final perDay = view.daysLeft > 0 ? left ~/ view.daysLeft : 0;
    return perDay < 100
        ? l10n.budgetMeansLeftOnly(formatRupees(Paise(left)))
        : l10n.budgetMeansLeft(
            formatRupees(Paise(left)),
            formatRupees(Paise(perDay)),
          );
  }
}
