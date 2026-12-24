import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/money_input.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_calculator.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../profile/profile_providers.dart' show overallBudgetProvider;
import '../shell/fincy_snack.dart';
import 'budget_amount.dart';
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
  final _amount = TextEditingController();
  bool _filled = false;
  bool _invalid = false;
  bool _failed = false;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// The field's text without its grouping.
  String get _digits => _amount.text.replaceAll(',', '');

  void _leave() =>
      context.canPop() ? context.pop() : context.go(Routes.budgets);

  void _refresh() => ref
    ..invalidate(budgetUsageProvider)
    ..invalidate(overallBudgetProvider);

  void _set(int paise) {
    final text = groupRupees(paiseToInput(paise));
    _amount.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _typed() => setState(() {
    _invalid = false;
    _failed = false;
  });

  Future<void> _save() async {
    // The plan can lapse while the form is open: check again before writing.
    if (widget.category != null && !ref.read(entitlementProvider).premium) {
      context.push(Routes.paywall);
      return;
    }
    final paise = parseBudgetPaise(_digits);
    if (paise == null) {
      setState(() {
        _invalid = true;
        _failed = false;
      });
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final saved = AppLocalizations.of(context).budgetSaved;
    setState(() {
      _invalid = false;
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
    if (usage != null && !_filled) {
      _filled = true;
      _set(usage.limit.value);
    }
    final view = usage == null
        ? null
        : BudgetView.monthly(usage, budgetDay(ref.watch(nowProvider)));
    final typed = parseBudgetPaise(_digits) ?? view?.limit.value ?? 0;

    return FincyScaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.s24),
        children: [
          FincyScreenHeader(title: l10n.budgetNamed(name), onBack: _leave),
          if (view == null)
            ref.watch(budgetUsageProvider).hasValue
                ? EmptyState(
                    title: l10n.budgetGone,
                    message: l10n.budgetGoneMessage,
                    actionLabel: l10n.budgetGoneAction,
                    onAction: () => context.go(Routes.budgets),
                  )
                : LoadingState(message: l10n.budgetsLoading)
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.screen),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Above the field, where large text can wrap it; read once,
                  // as the field's name.
                  ExcludeSemantics(
                    child: Text(
                      l10n.budgetNewAmountLabel,
                      style: FincyType.s.copyWith(color: colors.soft),
                    ),
                  ),
                  _Fitted(
                    text: _amount.text,
                    style: FincyType.n60.copyWith(color: colors.text),
                    builder: (style) => Semantics(
                      label: l10n.budgetNewAmountLabel,
                      child: TextField(
                        controller: _amount,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                          budgetGrouping,
                        ],
                        style: style,
                        decoration: InputDecoration(
                          errorText: _invalid
                              ? l10n.budgetNewAmountInvalid
                              : _failed
                              ? l10n.budgetNewFailed
                              : null,
                          errorMaxLines: 3,
                          suffixIcon: AmountCalculatorButton(
                            controller: _amount,
                            maxPaise: maxBudgetPaise,
                            onChanged: (_) => _typed(),
                          ),
                        ),
                        onChanged: (_) => _typed(),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  Text(
                    _means(l10n, view, typed),
                    style: FincyType.p.copyWith(color: colors.soft),
                  ),
                  const SizedBox(height: Space.s16),
                  Wrap(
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
                            onTap: () {
                              _set(paise);
                              _typed();
                            },
                          ),
                    ],
                  ),
                  const SizedBox(height: Space.s32),
                  FincyButton(
                    label: l10n.budgetNewSave,
                    onPressed: _save,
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

/// Gives [builder] [style] shrunk until [text] fits the field, so a long
/// amount at large text is never cut.
class _Fitted extends StatelessWidget {
  const _Fitted({
    required this.text,
    required this.style,
    required this.builder,
  });

  final String text;
  final TextStyle style;
  final Widget Function(TextStyle style) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      // The calculator button and the caret take their share.
      final room = box.maxWidth - Space.minTarget - Space.s8;
      final width = painter.width;
      painter.dispose();
      return builder(
        width <= room
            ? style
            : FincyType.sized(style, style.fontSize! * room / width),
      );
    },
  );
}
