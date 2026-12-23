import 'package:fincy_engine/fincy_engine.dart'
    show BudgetSuggestion, BudgetUsage;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../profile/profile_providers.dart' show overallBudgetProvider;
import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_button.dart';
import '../shell/fincy_snack.dart';
import '../../widgets/fincy_scaffold.dart';
import '../categories/category_editor.dart';
import 'budget_amount.dart';
import 'budget_providers.dart';
import '../../widgets/fincy_card.dart';

/// The new-budget screen: a monthly limit in rupees and what it applies to.
/// Free users can set the overall budget only; a category choice opens the
/// paywall. A choice that already has a budget can also be removed here, on
/// any plan.
class BudgetNewPage extends ConsumerStatefulWidget {
  const BudgetNewPage({super.key});

  @override
  ConsumerState<BudgetNewPage> createState() => _BudgetNewPageState();
}

class _BudgetNewPageState extends ConsumerState<BudgetNewPage> {
  final _amount = TextEditingController();
  String? _category;
  bool _invalid = false;
  bool _failed = false;
  bool _saving = false;

  /// The user typed in the amount field: a suggestion no longer fills it.
  bool _edited = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// Fills an untouched amount with [offer], and empties it again when the
  /// offer no longer applies (another category).
  void _fill(BudgetSuggestion? offer) {
    if (_edited) return;
    final text = offer == null ? '' : '${offer.amount.value ~/ 100}';
    if (_amount.text == text) return;
    _invalid = false;
    _amount.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  /// The choices with a budget now; null stands for the overall one.
  Set<String?> get _budgeted => {
    for (final u
        in ref.read(budgetUsageProvider).value ?? const <BudgetUsage>[])
      u.category,
  };

  void _pick(String? category) {
    if (category != null &&
        !ref.read(entitlementProvider).premium &&
        !_budgeted.contains(category)) {
      context.push(Routes.paywall);
      return;
    }
    setState(() => _category = category);
  }

  /// Makes a category here. A free plan only gets the category (a budget per
  /// category is Premium); a Premium one is picked at once.
  Future<void> _newCategory() async {
    final made = await showCategoryEditor(context);
    if (made == null || !mounted) return;
    if (ref.read(entitlementProvider).premium) {
      setState(() => _category = made.id);
    } else {
      setState(() {});
    }
  }

  Future<void> _save() async {
    // The plan can lapse while the form is open: check again before writing.
    if (_category != null && !ref.read(entitlementProvider).premium) {
      context.push(Routes.paywall);
      return;
    }
    final paise = parseBudgetPaise(_amount.text);
    if (paise == null) {
      setState(() {
        _invalid = true;
        _failed = false;
      });
      return;
    }
    setState(() {
      _invalid = false;
      _failed = false;
      _saving = true;
    });
    try {
      await ref.read(saveBudgetProvider)(
        category: _category,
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
    _refresh();
    if (!mounted) return;
    _leave();
  }

  Future<void> _remove() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final category = _category;
    final ok = await confirmDestructive(
      context,
      title: l10n.budgetRemoveTitle(
        category == null
            ? l10n.budgetNewOverall
            : categoryLabel(l10n, category),
      ),
      message: l10n.budgetRemoveMessage,
      confirmLabel: l10n.budgetRemoveConfirm,
      cancelLabel: l10n.cancel,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(saveBudgetProvider)(category: category, monthlyPaise: 0);
    } on Object {
      if (mounted) setState(() => _saving = false);
      showFincySnack(messenger, l10n.budgetRemoveFailed);
      return;
    }
    if (!mounted) return;
    _refresh();
    showFincySnack(messenger, l10n.budgetRemoved);
    _leave();
  }

  void _refresh() => ref
    ..invalidate(budgetUsageProvider)
    ..invalidate(overallBudgetProvider);

  void _leave() =>
      context.canPop() ? context.pop() : context.go(Routes.budgets);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final premium = ref.watch(entitlementProvider).premium;
    final loaded = ref.watch(budgetUsageProvider).hasValue;
    final budgeted = _budgeted;
    final suggestion = ref.watch(budgetSuggestionProvider).value;
    // Only the overall budget is suggested, and only while there is none.
    final offer = loaded && _category == null && !budgeted.contains(null)
        ? suggestion
        : null;
    _fill(offer);
    final error = _invalid
        ? l10n.budgetNewAmountInvalid
        : _failed
        ? l10n.budgetNewFailed
        : null;

    return FincyScaffold(
      body: Column(
        children: [
          Expanded(
            // The header scrolls with the choices, so with the keyboard up
            // the chips never slide under a fixed bar and get cut off.
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(
                left: Space.screen,
                right: Space.screen,
                bottom: Space.s16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.s8),
                    child: Row(
                      children: [
                        FincyCard(
                          radius: Radii.pill,
                          child: SizedBox.square(
                            dimension: Space.minTarget,
                            child: BackButton(onPressed: _leave),
                          ),
                        ),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              budgeted.contains(_category)
                                  ? l10n.budgetEditTitle
                                  : l10n.budgetNewTitle,
                              textAlign: TextAlign.center,
                              style: text.titleLarge,
                            ),
                          ),
                        ),
                        if (budgeted.contains(_category))
                          FincyCard(
                            radius: Radii.pill,
                            child: IconButton(
                              tooltip: l10n.budgetRemove,
                              constraints: const BoxConstraints(
                                minWidth: Space.minTarget,
                                minHeight: Space.minTarget,
                              ),
                              color: colors.error,
                              onPressed: _saving ? null : _remove,
                              icon: const Icon(Icons.delete_outline_rounded),
                            ),
                          )
                        else
                          const SizedBox.square(dimension: Space.minTarget),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.budgetNewCategoryTitle,
                      style: text.titleMedium,
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  Wrap(
                    spacing: Space.s8,
                    runSpacing: Space.s8,
                    children: [
                      _Choice(
                        label: l10n.budgetNewOverall,
                        selected: _category == null,
                        onTap: () => _pick(null),
                      ),
                      for (final c in customFirst(
                        ref.watch(categoryOrderProvider),
                      ))
                        _Choice(
                          label: categoryLabel(l10n, c),
                          selected: _category == c,
                          locked: !premium && !budgeted.contains(c),
                          onTap: () => _pick(c),
                        ),
                      _Choice(
                        key: const ValueKey('budget-new-category'),
                        label: l10n.categoryNew,
                        selected: false,
                        onTap: _newCategory,
                      ),
                    ],
                  ),
                  if (!premium) ...[
                    const SizedBox(height: Space.s12),
                    Text(
                      l10n.budgetNewCategoryHint,
                      style: text.bodySmall!.copyWith(color: colors.text3),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // The amount and the action sit together at the bottom, so they
          // end up right above the keyboard. The line on top marks where the
          // choices scroll under, so a half-shown chip reads as scrolled,
          // not clipped.
          FincyCard(
            key: const ValueKey('budget-new-bar'),
            flatBottom: true,
            padding: const EdgeInsets.fromLTRB(
              Space.screen,
              Space.s12,
              Space.screen,
              Space.s24,
            ),
            child: FincyBottomBar(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _amount,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    style: text.headlineMedium,
                    decoration: InputDecoration(
                      labelText: l10n.budgetNewAmountLabel,
                      prefixText: '₹ ',
                      errorText: error,
                      helperText: offer == null || _edited
                          ? null
                          : l10n.budgetSuggestBasis(offer.months),
                    ),
                    onChanged: (_) => setState(() {
                      _edited = true;
                      _invalid = false;
                      _failed = false;
                    }),
                  ),
                  const SizedBox(height: Space.s16),
                  FincyButton(
                    label: l10n.budgetNewSave,
                    onPressed: _save,
                    loading: _saving,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.locked = false,
  });

  final String label;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      hint: locked ? l10n.budgetNewLockedHint : null,
      excludeSemantics: true,
      label: label,
      onTap: onTap,
      child: FincyCard(
        radius: Radii.pill,
        selected: selected,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (locked) ...[
                  Icon(
                    Icons.lock_outline,
                    size: Sizes.pillIcon,
                    color: colors.text3,
                  ),
                  const SizedBox(width: Space.s8),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: text.labelLarge!.copyWith(color: colors.text),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
