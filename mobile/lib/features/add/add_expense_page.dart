import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart'
    show Direction, Paise, splitPick;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/clock.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/subcategories.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/number_tokens.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/reveal.dart';
import '../../widgets/amount_calc.dart';
import '../../widgets/amount_pad.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/fincy_date_picker.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../categories/category_editor.dart';
import '../categories/subcategory_chips.dart';
import '../categories/subcategory_editor.dart';
import '../shell/fincy_snack.dart';
import '../transaction/category_sheet.dart';
import 'entry_details_form.dart';

/// Hours past an IST midnight: the time of day an entry dated by picking a day
/// gets (12:00 IST), like a statement row with no time.
const _noonHour = 12;

/// What the balance-gap notice knows about the entry it asks for: which way
/// the money went, how much, when, and which bank account. Read from the
/// route's query (`dir`, `amount` in paise, `at` in UTC millis, `bank`,
/// `acct`); a part that is missing or unreadable is left out.
class AddPrefill {
  const AddPrefill({
    this.direction,
    this.amount,
    this.at,
    this.bank,
    this.acct,
  });

  factory AddPrefill.fromQuery(Map<String, String> q) {
    final paise = int.tryParse(q['amount'] ?? '');
    final millis = int.tryParse(q['at'] ?? '');
    return AddPrefill(
      direction: switch (q['dir']) {
        'in' => Direction.credit,
        'out' => Direction.debit,
        _ => null,
      },
      amount: paise == null || paise <= 0 ? null : Paise(paise),
      at: millis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
      bank: q['bank'],
      acct: q['acct'],
    );
  }

  final Direction? direction;
  final Paise? amount;
  final DateTime? at;
  final String? bank;
  final String? acct;
}

/// From this text size up the number pad scrolls with the rest.
const _pinMaxScale = 1.3;

/// From this width the direction chips sit in the header.
const _headerWidth = 360;

/// The least height left over the pinned number pad.
const _minAbovePad = 160.0;

/// Adds an expense by hand: amount on the number pad, a category, Save. The entry
/// goes through the engine like any other and is dated now (IST).
class AddExpensePage extends ConsumerStatefulWidget {
  const AddExpensePage({super.key, this.prefill = const AddPrefill()});

  final AddPrefill prefill;

  @override
  ConsumerState<AddExpensePage> createState() => _AddExpensePageState();
}

class _AddExpensePageState extends ConsumerState<AddExpensePage> {
  /// What the number pad has typed: digits, paise and sums.
  late AmountCalc _calc = AmountCalc(
    initialPaise: widget.prefill.amount?.value ?? 0,
  );

  /// A category, or a pick with a subcategory of it.
  late String _category = _received ? 'from_people' : kCategories.first;
  late bool _received = widget.prefill.direction == Direction.credit;
  bool _saving = false;

  /// The optional words for this entry, trimmed; empty when not given.
  EntryDetails _details = (name: '', note: '');

  /// The exact instant of the entry; null means now. Set by a prefill, or by
  /// picking another day.
  late DateTime? _at = widget.prefill.at;

  void _direction(int index) {
    final received = index == 1;
    if (received == _received) return;
    setState(() {
      _received = received;
      _category = received ? 'from_people' : kCategories.first;
    });
  }

  /// Dates the entry [picked] (an IST day). The same day keeps its time;
  /// today is now (never a future noon); another day is noon IST.
  void _setDay(DateTime picked) {
    final now = ref.read(nowProvider);
    if (DateUtils.isSameDay(picked, istDay(_at ?? now))) return;
    setState(() {
      _at = DateUtils.isSameDay(picked, istDay(now))
          ? null
          : istDayStartUtc(
              picked.year,
              picked.month,
              picked.day,
            ).add(const Duration(hours: _noonHour));
    });
  }

  Future<void> _pickDay() async {
    final now = ref.read(nowProvider);
    final picked = await showFincyDatePicker(
      context,
      today: istDay(now),
      initial: istDay(_at ?? now),
    );
    if (picked != null && mounted) _setDay(picked);
  }

  Future<void> _editDetails() async {
    final edited = await showFincyBottomSheet<EntryDetails>(
      context,
      title: AppLocalizations.of(context).addDetailsTitle,
      builder: (_) => EntryDetailsForm(details: _details),
    );
    if (edited != null && mounted) setState(() => _details = edited);
  }

  void _press(String key) {
    final next = _calc.press(key);
    if (next.totalPaise == _calc.totalPaise && next.sumText == _calc.sumText) {
      // A point, or a key that cannot apply.
      setState(() => _calc = next);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _calc = next);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final route = ModalRoute.of(context);
    final paise = _calc.paise;
    if (paise == null) return;
    final amount = Paise(paise);
    final withPaise = paise % 100 != 0;
    final DateTime occurredAt = _at ?? ref.read(clockSourceProvider)();
    // With no name of its own the entry is titled by its category.
    final label = _details.name.isEmpty
        ? categoryLabel(l10n, splitPick(_category).category)
        : _details.name;
    setState(() => _saving = true);
    try {
      final engine = ref.read(engineProvider);
      if (_received) {
        await engine.addManualIncome(
          amount: amount,
          occurredAt: occurredAt,
          label: label,
          category: _category,
          bank: widget.prefill.bank,
          accountLast4: widget.prefill.acct,
          note: _details.note,
        );
      } else {
        await engine.addManualExpense(
          amount: amount,
          occurredAt: occurredAt,
          label: label,
          category: _category,
          bank: widget.prefill.bank,
          accountLast4: widget.prefill.acct,
          note: _details.note,
        );
      }
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      showFincySnack(messenger, l10n.addSaveFailed);
      return;
    }
    // Back pressed during the save already left: popping again would close
    // the screen underneath.
    if (mounted && (route?.isActive ?? true)) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(Routes.home);
      }
    }
    // After leaving: the snack lifts for the page it shows on (Home's nav).
    showFincySnack(
      messenger,
      (_received ? l10n.addSavedReceived : l10n.addSaved)(
        formatRupees(amount, paise: withPaise),
      ),
    );
  }

  bool _padShown = false;

  /// The pad opens with the page where the fixed one is out of view.
  void _openPadOnce() {
    if (_padShown) return;
    _padShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _calc.isEmpty) unawaited(_openPad());
    });
  }

  /// The number pad in a sheet, with the amount it makes above it.
  Future<void> _openPad() {
    final l10n = AppLocalizations.of(context);
    return showFincyBottomSheet<void>(
      context,
      title: l10n.addAmountLabel,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, redraw) => Column(
          key: const ValueKey('add-pad-sheet'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                _calc.hasSum
                    ? '${_calc.sumText} = ${_calc.totalText}'
                    : _calc.totalText,
                maxLines: 1,
                style: FincyType.n44,
              ),
            ),
            const SizedBox(height: Space.s8),
            AmountPad(
              onKey: (key) {
                _press(key);
                redraw(() {});
              },
            ),
            const SizedBox(height: Space.s8),
            FincyButton(
              key: const ValueKey('add-pad-done'),
              label: l10n.dateDone,
              onPressed: () => Navigator.of(sheet).pop(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final category = splitPick(_category).category;
    void choose(String pick) => setState(() => _category = pick);
    // Rebuilds when the user's own subcategories arrive or change.
    ref.watch(customSubcategoriesProvider);
    final now = ref.watch(nowProvider);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final smallText = scale <= _pinMaxScale;
    // The two chips fit beside the back button on all but narrow screens.
    final inHeader =
        smallText && MediaQuery.sizeOf(context).width >= _headerWidth;
    final direction = [
      for (final (i, label) in [l10n.addSpent, l10n.addReceived].indexed)
        FincyChip(
          key: ValueKey('add-dir-$i'),
          label: label,
          single: true,
          selected: _received == (i == 1),
          onTap: () => _direction(i),
        ),
    ];

    final today = istDay(now);
    final day = istDay(_at ?? now);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final isToday = DateUtils.isSameDay(day, today);
    final isYesterday = DateUtils.isSameDay(day, yesterday);
    final date = isToday || isYesterday ? null : formatIstDate(_at!);

    final choices = <Widget>[
      const SizedBox(height: Space.s8),
      _CategoryChips(
        selected: category,
        categories: _received ? incomeChoices('from_people') : null,
        onChanged: choose,
      ),
      Reveal(
        child: !_received && subcategoriesOf(category).isNotEmpty
            ? SubcategoryChips(
                category: category,
                current: _category,
                onPick: choose,
                onAdd: () => addSubcategory(context, category, choose),
                oneRow: true,
              )
            : null,
      ),
      Wrap(
        spacing: Space.s8,
        children: [
          FincyChip(
            key: const ValueKey('add-day-today'),
            label: l10n.addToday,
            single: true,
            selected: isToday,
            onTap: () => _setDay(today),
          ),
          FincyChip(
            key: const ValueKey('add-day-yesterday'),
            label: l10n.addYesterday,
            single: true,
            selected: isYesterday,
            onTap: () => _setDay(yesterday),
          ),
          FincyChip(
            key: const ValueKey('add-date'),
            label: date ?? l10n.addPickDate,
            semanticsLabel: '${l10n.addDate}: ${date ?? l10n.addPickDate}',
            icon: Icons.calendar_today_outlined,
            single: true,
            selected: date != null,
            onTap: _pickDay,
          ),
        ],
      ),
      const SizedBox(height: Space.s8),
    ];
    Widget card({VoidCallback? onPad}) => _AmountCard(
      category: category,
      received: _received,
      calc: _calc,
      details: _details,
      onDetails: _editDetails,
      onPad: onPad,
    );
    final pad = Padding(
      padding: const EdgeInsets.only(bottom: Space.s8),
      child: AmountPad(onKey: _press),
    );

    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(
            title: _received ? l10n.addTitleReceived : l10n.addTitle,
            action: inHeader
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: Space.s8,
                    children: direction,
                  )
                : null,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s12),
              child: LayoutBuilder(
                builder: (context, box) {
                  // With room, the pad stays put and the rest fills what is
                  // over it; else all of it scrolls.
                  final pin =
                      smallText &&
                      box.maxHeight >= KeypadTokens.height + _minAbovePad;
                  // The card sits 12 from the edge; the rest, 20.
                  Widget inset(Widget child) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s8),
                    child: child,
                  );
                  final above = <Widget>[
                    if (!inHeader) ...[
                      inset(Wrap(spacing: Space.s8, children: direction)),
                      const SizedBox(height: Space.s8),
                    ],
                    // Unpinned, the keys are further down: the card opens
                    // them over the page.
                    if (pin) Expanded(child: card()) else card(onPad: _openPad),
                    for (final choice in choices) inset(choice),
                  ];
                  if (!pin) {
                    _openPadOnce();
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [...above, inset(pad)],
                      ),
                    );
                  }
                  return Column(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, over) => SingleChildScrollView(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: over.maxHeight,
                              ),
                              child: IntrinsicHeight(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: above,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      inset(pad),
                    ],
                  );
                },
              ),
            ),
          ),
          FincyBottomBar(
            child: Padding(
              padding: EdgeInsets.only(
                left: Space.screen,
                right: Space.screen,
                bottom: Space.s16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: FincyButton(
                key: const ValueKey('add-save'),
                label: _saving
                    ? l10n.addSaving
                    : _received
                    ? l10n.addTitleReceived
                    : l10n.addTitle,
                busy: _saving,
                onPressed: _calc.paise == null ? null : _save,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The entry being made, on its category's silk: the category, the amount (or
/// the sum) and the line that opens its name and note.
class _AmountCard extends StatelessWidget {
  const _AmountCard({
    required this.category,
    required this.received,
    required this.calc,
    required this.details,
    required this.onDetails,
    this.onPad,
  });

  /// Opens the number pad over the page, where the fixed one is out of view.
  final VoidCallback? onPad;

  final String category;
  final bool received;
  final AmountCalc calc;
  final EntryDetails details;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    const ink = Pigments.onBrass;
    final error = calc.isEmpty
        ? null
        : switch (calc.error) {
            AmountError.divideByZero => l10n.calcDivideByZero,
            AmountError.notPositive => l10n.calcNotPositive,
            AmountError.aboveMax => l10n.calcAboveMax(
              formatRupees(Paise(calc.maxPaise), paise: true),
            ),
            null => null,
          };
    final words = details.name.isNotEmpty
        ? details.name
        : details.note.isNotEmpty
        ? l10n.addNoteAdded
        : received
        ? l10n.addWhoFrom
        : l10n.addWhat;
    return CoverCard(
      pigment: Pigments.of(category),
      padding: const EdgeInsets.fromLTRB(
        Space.screen,
        Space.s12,
        Space.screen,
        Space.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  categoryLabel(l10n, category),
                  style: text.bodyMedium!.copyWith(color: ink),
                ),
              ),
              if (onPad != null)
                IconButton(
                  key: const ValueKey('add-open-pad'),
                  tooltip: l10n.addOpenPad,
                  color: ink,
                  icon: const Icon(Icons.dialpad),
                  onPressed: onPad,
                ),
            ],
          ),
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: l10n.addAmountLabel,
            value: l10n.addAmountValue(calc.totalText.substring(1)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Scrolls from the end, so the newest key is in view.
                Reveal(
                  child: calc.hasSum
                      ? SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          reverse: true,
                          child: Text(
                            calc.sumText,
                            key: const ValueKey('amount-sum'),
                            style: FincyType.p.copyWith(color: ink),
                          ),
                        )
                      : null,
                ),
                ExcludeSemantics(
                  excluding: !calc.hasSum,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      calc.totalText,
                      key: const ValueKey('amount-total'),
                      maxLines: 1,
                      style: FincyType.n44.copyWith(color: ink),
                    ),
                  ),
                ),
                Reveal(
                  child: error == null
                      ? null
                      : Semantics(
                          liveRegion: true,
                          child: Text(
                            error,
                            style: text.bodySmall!.copyWith(color: ink),
                          ),
                        ),
                ),
              ],
            ),
          ),
          Semantics(
            container: true,
            button: true,
            label: words,
            excludeSemantics: true,
            onTap: onDetails,
            child: ControlTap(
              key: const ValueKey('add-details'),
              onTap: onDetails,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: ink.withValues(alpha: TxnTokens.onSilkLine),
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s12),
                  child: Text(
                    words,
                    maxLines: TxnTokens.cardWordLines,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyLarge!.copyWith(color: ink),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChips extends ConsumerWidget {
  const _CategoryChips({
    required this.selected,
    required this.onChanged,
    this.categories,
  });

  final String selected;

  /// The chips to show, with no "New category" chip (custom categories are
  /// spend-only); null shows the user's spend categories.
  final List<String>? categories;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final fixed = this.categories;
    final categories = fixed ?? customFirst(ref.watch(categoryOrderProvider));
    return Semantics(
      label: l10n.addCategoryLabel,
      container: true,
      explicitChildNodes: true,
      // Bleeds to the screen edge like a scrolling chip row.
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          spacing: Space.s8,
          children: [
            if (fixed == null)
              FincyChip(
                key: const ValueKey('add-cat-search'),
                label: l10n.listSearchHint,
                icon: Icons.search_rounded,
                onTap: () async {
                  final picked = await showCategoryPicker(context);
                  if (picked != null && context.mounted) onChanged(picked);
                },
              ),
            for (final category in categories)
              FincyChip(
                key: ValueKey('add-cat-$category'),
                label: categoryLabel(l10n, category),
                category: category,
                icon: categoryIcon(category),
                single: true,
                selected: category == selected,
                onTap: () => onChanged(category),
              ),
            if (fixed == null)
              FincyChip(
                key: const ValueKey('add-cat-new'),
                label: l10n.categoryNew,
                icon: Icons.add_rounded,
                onTap: () async {
                  final made = await showCategoryEditor(context);
                  if (made != null && context.mounted) onChanged(made.id);
                },
              ),
          ],
        ),
      ),
    );
  }
}
