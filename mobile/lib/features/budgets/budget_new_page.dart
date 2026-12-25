import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/category_order.dart';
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
import '../../widgets/app_tile.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_check.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/list_search.dart';
import '../../widgets/fincy_date_picker.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/list_row.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../../widgets/search_field.dart';
import '../categories/category_editor.dart';
import '../profile/profile_providers.dart' show overallBudgetProvider;
import '../shell/fincy_snack.dart';
import 'budget_data.dart';
import 'budget_edit_page.dart';
import 'budget_providers.dart';

/// The longest name a custom budget takes.
const _nameLength = 30;

/// Categories offered before "More", so the pad stays in reach.
const _chipCount = 4;

enum _Step { one, build, payees, amount }

/// A new budget. One category (or the overall one) is a chip and a number
/// pad; "Custom" walks through a name, what it covers, how long and then the
/// amount. With [customId] it edits that custom budget, and can remove it.
/// Free users may set the overall budget only.
class BudgetNewPage extends ConsumerStatefulWidget {
  const BudgetNewPage({super.key, this.category, this.customId});

  /// Picked at the start.
  final String? category;
  final int? customId;

  @override
  ConsumerState<BudgetNewPage> createState() => _BudgetNewPageState();
}

/// Someone paid, or a shop under all the names its payments give it.
typedef _Payee = ({String label, Set<String> keys});

class _BudgetNewPageState extends ConsumerState<BudgetNewPage> {
  late var _step = widget.customId == null ? _Step.one : _Step.build;

  /// The chip the user (or the link) picked; until then the overall budget
  /// when it has none.
  late String? _category = widget.category;
  late bool _chosen = widget.category != null;

  var _calc = AmountCalc(maxPaise: maxBudgetPaise);

  final _scroll = ScrollController();

  /// The user used the pad: a suggestion no longer fills the amount.
  bool _edited = false;
  final _name = TextEditingController();
  final _search = TextEditingController();
  final _categories = <String>{};
  final _payees = <String>{};
  var _period = BudgetPeriod.month;
  DateTimeRange? _range;

  /// Every category is offered, not only the first [_chipCount].
  bool _allChips = false;

  /// The link's category had a budget when the page opened: it is edited,
  /// never written over as new. Null until the budgets are read.
  bool? _existing;

  /// The custom budget being edited, once read.
  CustomBudget? _editing;

  /// The custom budget to edit could not be read.
  bool _loadFailed = false;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.customId != null) _load(widget.customId!);
  }

  Future<void> _load(int id) async {
    if (_loadFailed) setState(() => _loadFailed = false);
    final List<CustomBudget> all;
    try {
      all = await ref.read(engineProvider).customBudgets();
    } on Object {
      if (mounted) setState(() => _loadFailed = true);
      return;
    }
    final found = all.where((b) => b.id == id).firstOrNull;
    if (!mounted) return;
    if (found == null) return _leave();
    setState(() {
      _editing = found;
      _name.text = found.name;
      _categories.addAll(found.categories);
      _payees.addAll(found.payees);
      _period = found.period;
      if (found.firstDay != null) {
        _range = DateTimeRange(start: found.firstDay!, end: found.lastDay!);
      }
      _calc = AmountCalc(
        initialPaise: found.amount.value,
        maxPaise: maxBudgetPaise,
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _name.dispose();
    _search.dispose();
    super.dispose();
  }

  bool get _premium => ref.read(entitlementProvider).premium;

  void _go(_Step step) {
    // A new step starts at its top.
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _step = step;
      _error = null;
    });
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.go(Routes.budgets);

  /// One step back, or off the page from the first one.
  void _back() {
    final editing = widget.customId != null;
    switch (_step) {
      case _Step.one:
        _leave();
      case _Step.build when editing:
        _leave();
      case _Step.build:
        _calc = AmountCalc(maxPaise: maxBudgetPaise);
        _edited = false;
        _go(_Step.one);
      case _Step.payees || _Step.amount:
        _go(_Step.build);
    }
  }

  /// The monthly budgets already made; null stands for the overall one.
  Set<String?> get _budgeted => {
    for (final u
        in ref.read(budgetUsageProvider).value ?? const <BudgetUsage>[])
      u.category,
  };

  /// Null and false while nothing can be picked.
  (String?, bool) get _picked =>
      _chosen ? (_category, true) : (null, !_budgeted.contains(null));

  void _pick(String? category) {
    if (category != null && !_premium) {
      context.push(Routes.paywall);
      return;
    }
    setState(() {
      _category = category;
      _chosen = true;
      _error = null;
    });
  }

  /// Makes a category here. A free plan only gets the category (a budget per
  /// category is Premium); a Premium one is picked at once.
  Future<void> _newCategory() async {
    final made = await showCategoryEditor(context);
    if (made == null || !mounted) return;
    setState(() {
      if (!_premium) return;
      _category = made.id;
      _chosen = true;
    });
  }

  void _custom() {
    if (!_premium) {
      context.push(Routes.paywall);
      return;
    }
    _calc = AmountCalc(maxPaise: maxBudgetPaise);
    _go(_Step.build);
  }

  void _refresh() => ref
    ..invalidate(budgetUsageProvider)
    ..invalidate(customBudgetUsageProvider)
    ..invalidate(overallBudgetProvider);

  Future<void> _save(Future<Future<void> Function()> Function() write) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final refresh = _refresh;
    setState(() {
      _error = null;
      _saving = true;
    });
    final Future<void> Function() undo;
    try {
      undo = await write();
    } on Object {
      if (mounted) {
        setState(() {
          _error = l10n.budgetNewFailed;
          _saving = false;
        });
      }
      return;
    }
    refresh();
    if (!mounted) return;
    final container = ProviderScope.containerOf(context);
    showFincySnack(
      messenger,
      l10n.budgetSaved,
      actionLabel: widget.customId == null ? l10n.budgetUndo : null,
      onAction: widget.customId != null
          ? null
          : () async {
              try {
                await undo();
              } on Object {
                showFincySnack(messenger, l10n.budgetRemoveFailed);
                return;
              }
              container
                ..invalidate(budgetUsageProvider)
                ..invalidate(customBudgetUsageProvider)
                ..invalidate(overallBudgetProvider);
            },
    );
    _leave();
  }

  /// The amount on the pad, or null with the reason shown.
  int? _amount(AppLocalizations l10n) {
    final paise = _calc.paise;
    if (paise == null) setState(() => _error = l10n.budgetNewAmountInvalid);
    return paise;
  }

  Future<void> _saveOne() async {
    final l10n = AppLocalizations.of(context);
    final (category, chosen) = _picked;
    if (!chosen) {
      setState(() => _error = l10n.budgetNeedChoice);
      return;
    }
    // The plan can lapse while the form is open: check again before writing.
    if (category != null && !_premium) {
      context.push(Routes.paywall);
      return;
    }
    final paise = _amount(l10n);
    if (paise == null) return;
    final save = ref.read(saveBudgetProvider);
    final engine = ref.read(engineProvider);
    await _save(() async {
      // Undo puts back the limit this one replaces (none: removes it).
      final old = (await engine.budgets())
          .where((b) => b.category == category)
          .firstOrNull
          ?.monthlyLimit
          .value;
      await save(category: category, monthlyPaise: paise);
      return () => save(category: category, monthlyPaise: old ?? 0);
    });
  }

  Future<void> _saveCustom() async {
    final l10n = AppLocalizations.of(context);
    if (!_premium) {
      context.push(Routes.paywall);
      return;
    }
    final paise = _amount(l10n);
    if (paise == null) return;
    final save = ref.read(saveCustomBudgetProvider);
    final engine = ref.read(engineProvider);
    await _save(() async {
      final id = await save(
        id: widget.customId,
        name: _name.text,
        paise: paise,
        period: _period,
        firstDay: _range?.start,
        lastDay: _range?.end,
        categories: _categories,
        payees: _payeeKeys(ref.read(ledgerProvider).value ?? const []),
      );
      return () => engine.deleteCustomBudget(id);
    });
  }

  /// Removing needs no plan.
  Future<void> _remove() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.budgetRemoveTitle(_editing!.name),
      goes: l10n.budgetRemoveGoes,
      stays: l10n.budgetRemoveStays,
      permanent: false,
      confirmLabel: l10n.budgetRemoveConfirm,
      cancelLabel: l10n.budgetKeep,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(engineProvider).deleteCustomBudget(widget.customId!);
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

  void _toBuildNext() {
    final l10n = AppLocalizations.of(context);
    final range = _range;
    final wrong = _name.text.trim().isEmpty
        ? l10n.budgetNeedName
        : _categories.isEmpty && _payees.isEmpty
        ? l10n.budgetNeedCover
        : _period != BudgetPeriod.dates
        ? null
        : range == null
        ? l10n.budgetNeedDates
        : range.end.difference(range.start).inDays >= maxBudgetDays
        ? l10n.budgetDatesTooLong
        : null;
    if (wrong != null) {
      setState(() => _error = wrong);
    } else {
      _go(_Step.amount);
    }
  }

  Future<void> _pickDates() async {
    final picked = await showFincyDateRangePicker(
      context,
      today: istDay(ref.read(nowProvider)),
      allowFuture: true,
      initial: _range,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _range = picked;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.watch(entitlementProvider);
    final usage = ref.watch(budgetUsageProvider).value;
    if (widget.category != null && widget.customId == null && usage != null) {
      _existing ??= usage.any((u) => u.category == widget.category);
    }
    if (_existing == true) return BudgetEditPage(category: widget.category);
    // An empty form here would save over the budget that was not read.
    if (_loadFailed) {
      return FincyScaffold(
        body: Column(
          children: [
            FincyScreenHeader(title: l10n.budgetEditTitle, onBack: _leave),
            Expanded(
              child: ErrorState(
                title: l10n.budgetsErrorTitle,
                message: l10n.budgetsErrorMessage,
                actionLabel: l10n.budgetsErrorRetry,
                onAction: () => unawaited(_load(widget.customId!)),
              ),
            ),
          ],
        ),
      );
    }
    final title = switch (_step) {
      _Step.one => l10n.budgetNewTitle,
      _Step.build =>
        widget.customId == null ? l10n.budgetCustomTitle : l10n.budgetEditTitle,
      _Step.payees => l10n.budgetChoosePayees,
      _Step.amount => l10n.budgetAmountTitle,
    };
    final (body, pinned) = switch (_step) {
      _Step.one => _one(l10n),
      _Step.build => _build(l10n),
      _Step.payees => _choose(l10n),
      _Step.amount => _amountStep(l10n),
    };
    return PopScope(
      canPop: _step == _Step.one || (_step == _Step.build && _editing != null),
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: FincyScaffold(
        body: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.only(bottom: Space.s16),
                children: [
                  FincyScreenHeader(title: title, onBack: _back),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.screen,
                    ),
                    child: Morph(
                      child: Column(
                        key: ValueKey(_step),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: body,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            FincyBottomBar(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.screen,
                  Space.s8,
                  Space.screen,
                  Space.s16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Reveal(
                      child: _error == null
                          ? null
                          : Padding(
                              padding: const EdgeInsets.only(bottom: Space.s8),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: FincyType.s.copyWith(
                                    color: context.fincyColors.danger,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    Morph(
                      child: Column(
                        key: ValueKey(_step),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: pinned,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quiet(String text) =>
      Text(text, style: FincyType.s.copyWith(color: context.fincyColors.soft));

  /// Whether there is room to keep the pad over Save, so it is never scrolled
  /// to. Large text and short screens scroll it with the page instead.
  bool get _padPinned {
    final media = MediaQuery.of(context);
    return !stackButtons(context) &&
        media.size.height - media.viewInsets.bottom >= Sizes.pinnedPadHeight;
  }

  /// The pad and what was typed on it.
  List<Widget> _pad() => [
    AmountReadout(calc: _calc),
    const SizedBox(height: Space.s8),
    AmountPad(
      onKey: (key) => setState(() {
        _edited = true;
        _calc = _calc.press(key);
        _error = null;
      }),
    ),
  ];

  (List<Widget>, List<Widget>) _one(AppLocalizations l10n) {
    final premium = _premium;
    final colors = context.fincyColors;
    final budgeted = _budgeted;
    final (picked, chosen) = _picked;
    final suggestion = ref.watch(budgetSuggestionProvider).value;
    // Only the overall budget is suggested, and only while there is none.
    final offer = chosen && picked == null && !budgeted.contains(null)
        ? suggestion
        : null;
    // An untouched amount follows the offer, and empties when it stops
    // applying (another category).
    final filled = offer?.amount.value ?? 0;
    if (!_edited && (_calc.paise ?? 0) != filled) {
      _calc = AmountCalc(initialPaise: filled, maxPaise: maxBudgetPaise);
      // The pinned error is drawn after the body, so it goes this frame.
      _error = null;
    }
    // A category's figure is only linked, never filled in.
    final past = picked == null
        ? null
        : ref.watch(categorySuggestionProvider(picked)).value;
    final link = past ?? (offer != null && _edited ? offer : null);
    final open = [
      for (final c in customFirst(ref.watch(categoryOrderProvider)))
        if (!budgeted.contains(c)) c,
    ];
    final shown = _allChips
        ? open
        : {
            ...open.take(_chipCount),
            if (open.contains(picked)) picked!,
          }.toList();
    final pad = [
      // Over the pad, so it is seen without scrolling.
      Reveal(
        child: link == null
            ? null
            : Center(
                child: TextButton(
                  key: const ValueKey('budget-use-suggestion'),
                  onPressed: () => setState(() {
                    _edited = true;
                    _calc = AmountCalc(
                      initialPaise: link.amount.value,
                      maxPaise: maxBudgetPaise,
                    );
                    _error = null;
                  }),
                  child: Text(
                    l10n.budgetUseSuggestion(
                      formatRupees(link.amount),
                      link.months,
                    ),
                    style: FincyType.p.copyWith(
                      color: colors.text,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
      ),
      ..._pad(),
      Reveal(
        child: offer != null && !_edited
            ? Padding(
                padding: const EdgeInsets.only(top: Space.s8),
                child: Center(
                  child: _quiet(l10n.budgetSuggestBasis(offer.months)),
                ),
              )
            : null,
      ),
    ];
    return (
      [
        _quiet(l10n.budgetNewCategoryTitle),
        const SizedBox(height: Space.s8),
        // A search looks through every category, not only those before "More".
        ListSearch<String>(
          items: open,
          text: (c) => categoryLabel(l10n, c),
          builder: (context, found) {
            final all = identical(found, open);
            return Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                FincyChip(
                  label: l10n.budgetCustom,
                  icon: premium ? Icons.add_rounded : Icons.lock_outline,
                  semanticsLabel: premium
                      ? null
                      : '${l10n.budgetCustom}, ${l10n.budgetNewLockedHint}',
                  onTap: _custom,
                ),
                if (!budgeted.contains(null))
                  FincyChip(
                    label: l10n.budgetNewOverall,
                    single: true,
                    selected: chosen && picked == null,
                    onTap: () => _pick(null),
                  ),
                for (final c in all ? shown : found)
                  FincyChip(
                    label: categoryLabel(l10n, c),
                    category: c,
                    single: true,
                    selected: chosen && picked == c,
                    icon: premium ? null : Icons.lock_outline,
                    semanticsLabel: premium
                        ? null
                        : '${categoryLabel(l10n, c)}, '
                              '${l10n.budgetNewLockedHint}',
                    onTap: () => _pick(c),
                  ),
                if (all && shown.length < open.length)
                  FincyChip(
                    key: const ValueKey('budget-more-categories'),
                    label: l10n.budgetMoreCategories,
                    onTap: () => setState(() => _allChips = true),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: Space.s8),
        // Outside the search: there to tap when nothing matches.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FincyChip(
            key: const ValueKey('budget-new-category'),
            label: l10n.categoryNew,
            onTap: _newCategory,
          ),
        ),
        if (!premium) ...[
          const SizedBox(height: Space.s12),
          _quiet(l10n.budgetNewCategoryHint),
        ],
        const SizedBox(height: Space.s16),
        if (!_padPinned) ...pad,
      ],
      [
        if (_padPinned) ...pad,
        FincyButton(
          label: l10n.budgetNewSave,
          onPressed: _saveOne,
          loading: _saving,
        ),
      ],
    );
  }

  (List<Widget>, List<Widget>) _build(AppLocalizations l10n) {
    final range = _range;
    final payees = _payeeChoices(
      ref.watch(ledgerProvider).value ?? const [],
    ).where(_isPicked).toList();
    return (
      [
        TextField(
          key: const ValueKey('budget-name'),
          controller: _name,
          maxLength: _nameLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.budgetName,
            hintText: l10n.budgetNameHint,
            counterText: '',
          ),
          onChanged: (_) => setState(() => _error = null),
        ),
        const SizedBox(height: Space.s24),
        _quiet(l10n.budgetCovers),
        const SizedBox(height: Space.s8),
        Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            for (final c in customFirst(ref.watch(categoryOrderProvider)))
              FincyChip(
                label: categoryLabel(l10n, c),
                category: c,
                selected: _categories.contains(c),
                onTap: () => setState(() {
                  if (!_categories.remove(c)) _categories.add(c);
                  _error = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: Space.s8),
        ListRow(
          title: _payees.isEmpty
              ? l10n.budgetAddPayees
              : l10n.budgetPayeesChosen(payees.length),
          subtitle: _payees.isEmpty
              ? l10n.budgetAddPayeesSub
              : [for (final p in payees) p.label].join(', '),
          leading: const FincyAppTile.icon(Icons.person_outline_rounded),
          chevron: true,
          onTap: () {
            _search.clear();
            _go(_Step.payees);
          },
        ),
        const SizedBox(height: Space.s16),
        _quiet(l10n.budgetHowLong),
        FincySegmented(
          keyPrefix: 'budget-period',
          labels: [l10n.budgetWeekly, l10n.budgetMonthly, l10n.budgetDates],
          selected: _period.index,
          onChanged: (i) => setState(() {
            _period = BudgetPeriod.values[i];
            _error = null;
          }),
        ),
        Reveal(
          child: _period == BudgetPeriod.dates
              ? Padding(
                  padding: const EdgeInsets.only(top: Space.s12),
                  child: FincyButton(
                    key: const ValueKey('budget-pick-dates'),
                    label: range == null
                        ? l10n.budgetPickDates
                        : l10n.budgetDatesSpan(
                            shortDay(range.start),
                            shortDay(range.end),
                          ),
                    icon: Icons.calendar_today_rounded,
                    kind: FincyButtonKind.secondary,
                    onPressed: _pickDates,
                  ),
                )
              : null,
        ),
      ],
      [
        FincyButton(label: l10n.budgetSetAmount, onPressed: _toBuildNext),
        if (_editing != null) ...[
          const SizedBox(height: Space.s8),
          FincyButton(
            label: l10n.budgetRemove,
            kind: FincyButtonKind.destructive,
            onPressed: _saving ? null : _remove,
          ),
        ],
      ],
    );
  }

  /// Everyone paid, from the payments on this phone, the latest paid first. A
  /// shop is one payee however its payments spell it, so it holds every key.
  List<_Payee> _payeeChoices(List<LedgerEntry> entries) {
    final byShop = <String, _Payee>{};
    final known = <String>{};
    for (final e in entries) {
      if (e.ledgerClass != LedgerClass.spend) continue;
      final key = payeeKeyOf(upiId: e.upiId, counterparty: e.counterparty);
      if (key == null || !known.add(key)) continue;
      final shop = e.merchantId;
      byShop
          .putIfAbsent(
            shop == null ? 'payee:$key' : 'shop:$shop',
            () => (
              label: e.merchantName ?? e.counterparty ?? e.upiId ?? key,
              keys: {},
            ),
          )
          .keys
          .add(key);
    }
    return [
      ...byShop.values,
      // Chosen ones stay listed even when no payment names them any more.
      for (final k in _payees)
        if (!known.contains(k)) (label: k, keys: {k}),
    ];
  }

  bool _isPicked(_Payee payee) => payee.keys.any(_payees.contains);

  /// The keys to budget: all of a chosen shop's, also of one chosen when it
  /// had fewer.
  Set<String> _payeeKeys(List<LedgerEntry> entries) => {
    for (final p in _payeeChoices(entries))
      if (_isPicked(p)) ...p.keys,
  };

  (List<Widget>, List<Widget>) _choose(AppLocalizations l10n) {
    final choices = _payeeChoices(ref.watch(ledgerProvider).value ?? const []);
    final chosen = choices.where(_isPicked).length;
    final query = _search.text.trim().toLowerCase();
    final shown = [
      for (final p in choices)
        if (p.label.toLowerCase().contains(query) ||
            p.keys.any((k) => k.contains(query)))
          p,
    ];
    void flip(_Payee p) => setState(
      () => _isPicked(p) ? _payees.removeAll(p.keys) : _payees.addAll(p.keys),
    );
    return (
      [
        FincySearchField(
          hint: l10n.budgetPayeeSearch,
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: Space.s8),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s24),
            child: _quiet(
              query.isEmpty
                  ? l10n.budgetNoPayeesYet
                  : l10n.budgetNoPayee(_search.text.trim()),
            ),
          ),
        for (final p in shown)
          ListRow(
            key: ValueKey('payee-${p.keys.first}'),
            title: p.label,
            leading: FincyAppTile.initial(p.label),
            keepChildSemantics: true,
            trailing: FincyCheck(
              value: _isPicked(p),
              label: p.label,
              onChanged: (_) => flip(p),
            ),
            onTap: () => flip(p),
          ),
      ],
      [
        FincyButton(
          label: chosen == 0 ? l10n.budgetDone : l10n.budgetDoneCount(chosen),
          onPressed: () => _go(_Step.build),
        ),
      ],
    );
  }

  (List<Widget>, List<Widget>) _amountStep(AppLocalizations l10n) {
    final entries = ref.watch(ledgerProvider).value ?? const [];
    final covers = [
      for (final c in _categories) categoryLabel(l10n, c),
      for (final p in _payeeChoices(entries))
        if (_isPicked(p)) p.label,
    ].join(', ');
    final when = switch (_period) {
      BudgetPeriod.week => l10n.budgetEveryWeek,
      BudgetPeriod.month => l10n.budgetEveryMonth,
      BudgetPeriod.dates => l10n.budgetDatesSpan(
        shortDay(_range!.start),
        shortDay(_range!.end),
      ),
    };
    final today = budgetDay(ref.watch(nowProvider));
    final (first, last) = switch (_period) {
      BudgetPeriod.week => (
        today.subtract(Duration(days: today.weekday - DateTime.monday)),
        today.add(Duration(days: DateTime.sunday - today.weekday)),
      ),
      BudgetPeriod.month => (
        DateTime.utc(today.year, today.month),
        DateTime.utc(today.year, today.month + 1, 0),
      ),
      BudgetPeriod.dates => (
        DateTime.utc(
          _range!.start.year,
          _range!.start.month,
          _range!.start.day,
        ),
        DateTime.utc(_range!.end.year, _range!.end.month, _range!.end.day),
      ),
    };
    final spent = customPayments(
      entries,
      categories: _categories,
      payees: _payeeKeys(entries),
      first: first,
      last: last,
    ).fold(0, (sum, e) => sum + e.amount.value);
    return (
      [
        Text(
          _name.text.trim(),
          maxLines: Sizes.payeeMaxLines,
          overflow: TextOverflow.ellipsis,
          style: FincyType.say26.copyWith(color: context.fincyColors.text),
        ),
        const SizedBox(height: Space.s4),
        _quiet('$when · $covers'),
        const SizedBox(height: Space.s4),
        _quiet(l10n.budgetAlreadySpent(formatRupees(Paise(spent)))),
        const SizedBox(height: Space.s16),
        if (!_padPinned) ..._pad(),
      ],
      [
        if (_padPinned) ...[..._pad(), const SizedBox(height: Space.s8)],
        FincyButton(
          label: l10n.budgetNewSave,
          onPressed: _saveCustom,
          loading: _saving,
        ),
      ],
    );
  }
}
