import 'package:fincy_engine/fincy_engine.dart' show Direction, Paise;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/home_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../categories/category_editor.dart';
import '../shell/fincy_snack.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_segmented.dart';
import '../splits/split_calendar_picker.dart';

const _paisePerRupee = 100;

/// Longest name and note an entry takes.
const _maxName = 40;
const _maxNote = 200;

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

/// Adds an expense by hand: amount on the keypad, a category, Save. The entry
/// goes through the engine like any other and is dated now (IST).
class AddExpensePage extends ConsumerStatefulWidget {
  const AddExpensePage({super.key, this.prefill = const AddPrefill()});

  final AddPrefill prefill;

  @override
  ConsumerState<AddExpensePage> createState() => _AddExpensePageState();
}

class _AddExpensePageState extends ConsumerState<AddExpensePage> {
  /// Whole rupees typed so far, no leading zeros.
  String _digits = '';
  late String _category = _received ? 'from_people' : kCategories.first;
  late bool _received = widget.prefill.direction == Direction.credit;
  bool _saving = false;

  /// The optional words for this entry, trimmed; empty when not given.
  ({String name, String note}) _details = (name: '', note: '');

  /// The exact instant of the entry; null means now. Set by a prefill, or by
  /// picking another day.
  late DateTime? _at = widget.prefill.at;

  /// Paise under the whole rupees of a prefilled amount. The keypad takes
  /// whole rupees only, so these ride along until the amount is edited.
  late int _extraPaise = (widget.prefill.amount?.value ?? 0) % _paisePerRupee;

  @override
  void initState() {
    super.initState();
    final rupees = (widget.prefill.amount?.value ?? 0) ~/ _paisePerRupee;
    _digits = rupees == 0 ? '' : '$rupees';
  }

  Paise get _amount => Paise(
    (_digits.isEmpty ? 0 : int.parse(_digits)) * _paisePerRupee + _extraPaise,
  );

  void _direction(int index) {
    final received = index == 1;
    if (received == _received) return;
    setState(() {
      _received = received;
      _category = received ? 'from_people' : kCategories.first;
    });
  }

  Future<void> _pickDay() async {
    final now = ref.read(nowProvider);
    final picked = await showSplitCalendar(
      context,
      day: istDay(_at ?? now),
      today: istDay(now),
    );
    if (picked == null) return;
    setState(() {
      // The same day keeps its time; today is now (never a future noon);
      // another day is noon IST.
      if (picked == istDay(_at ?? now)) return;
      if (picked == istDay(now)) {
        _at = null;
        return;
      }
      _at = istDayStartUtc(
        picked.year,
        picked.month,
        picked.day,
      ).add(const Duration(hours: _noonHour));
    });
  }

  Future<void> _editDetails() async {
    final edited = await showFincyBottomSheet<({String name, String note})>(
      context,
      title: AppLocalizations.of(context).addDetailsTitle,
      builder: (_) => _DetailsForm(details: _details),
    );
    if (edited != null && mounted) setState(() => _details = edited);
  }

  void _type(String keys) {
    final next = (_digits + keys).replaceFirst(RegExp(r'^0+'), '');
    if (next.length > AddTokens.maxRupeeDigits) return;
    HapticFeedback.selectionClick();
    setState(() {
      _digits = next;
      _extraPaise = 0;
    });
  }

  void _backspace() {
    if (_digits.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _digits = _digits.substring(0, _digits.length - 1);
      _extraPaise = 0;
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final amount = _amount;
    final DateTime occurredAt = _at ?? ref.read(nowProvider);
    // With no name of its own the entry is titled by its category.
    final label = _details.name.isEmpty
        ? categoryLabel(l10n, _category)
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
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(Routes.home);
    }
    // After leaving: the snack lifts for the page it shows on (Home's nav).
    showFincySnack(
      messenger,
      (_received ? l10n.addSavedReceived : l10n.addSaved)(formatRupees(amount)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final empty = _amount.value == 0;
    final shown = formatRupees(_amount).replaceFirst('₹', '');

    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(
            title: _received ? l10n.addTitleReceived : l10n.addTitle,
          ),
          Padding(
            padding: const EdgeInsets.only(
              left: Space.screen,
              right: Space.screen,
              bottom: Space.s12,
            ),
            child: FincySegmented(
              keyPrefix: 'add-dir',
              labels: [l10n.addSpent, l10n.addReceived],
              selected: _received ? 1 : 0,
              onChanged: _direction,
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: Space.screen),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Semantics(
                                container: true,
                                label: l10n.addAmountLabel,
                                value: l10n.addAmountValue(shown),
                                excludeSemantics: true,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '₹',
                                      style: Theme.of(context)
                                          .textTheme
                                          .displaySmall!
                                          .copyWith(color: colors.text2),
                                    ),
                                    const SizedBox(width: Space.s12),
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: DotMatrix.digits(
                                          shown,
                                          on: empty ? colors.text3 : null,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: Space.s8),
                                    SizedBox(
                                      width: AddTokens.caretWidth,
                                      height: AddTokens.caretHeight,
                                      child: ColoredBox(color: colors.accent),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: Space.s12),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: Space.s8,
                                runSpacing: Space.s8,
                                children: [
                                  _DateRow(at: _at, onTap: _pickDay),
                                  _Pill(
                                    key: const ValueKey('add-details'),
                                    icon: Icons.edit_outlined,
                                    value: _details.name.isNotEmpty
                                        ? _details.name
                                        : _details.note.isNotEmpty
                                        ? l10n.addNoteAdded
                                        : l10n.addDetails,
                                    onTap: _editDetails,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: Space.s16),
                        _CategoryChips(
                          selected: _category,
                          categories: _received
                              ? incomeChoices('from_people')
                              : null,
                          onChanged: (c) => setState(() => _category = c),
                        ),
                        const SizedBox(height: Space.s16),
                        _Keypad(
                          onKeys: _type,
                          onBackspace: _backspace,
                          backspaceLabel: l10n.addBackspace,
                        ),
                        const SizedBox(height: Space.s16),
                      ],
                    ),
                  ),
                ),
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
                label: _saving ? l10n.addSaving : l10n.addSave,
                busy: _saving,
                onPressed: empty ? null : _save,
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
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final fixed = this.categories;
    final categories = fixed ?? customFirst(ref.watch(categoryOrderProvider));
    return Semantics(
      label: l10n.addCategoryLabel,
      container: true,
      child: SizedBox(
        height: Space.minTarget,
        // Bleeds to the screen edge like the prototype's scrolling chip row.
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: categories.length + (fixed == null ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(width: Space.s8),
          itemBuilder: (context, i) {
            if (i == categories.length) {
              return Semantics(
                button: true,
                excludeSemantics: true,
                label: l10n.categoryNew,
                child: FincyCard(
                  key: const ValueKey('add-cat-new'),
                  radius: Radii.pill,
                  onTap: () async {
                    final made = await showCategoryEditor(context);
                    if (made != null && context.mounted) onChanged(made.id);
                  },
                  child: Center(
                    widthFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.s16,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: Sizes.tileIcon,
                            color: colors.text,
                          ),
                          const SizedBox(width: Space.s4),
                          Text(
                            l10n.categoryNew,
                            style: text.titleSmall!.copyWith(
                              color: colors.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
            final category = categories[i];
            final on = category == selected;
            return Semantics(
              button: true,
              selected: on,
              excludeSemantics: true,
              label: categoryLabel(l10n, category),
              child: FincyCard(
                key: ValueKey('add-cat-$category'),
                radius: Radii.pill,
                selected: on,
                onTap: () => onChanged(category),
                child: Center(
                  widthFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s16),
                    child: Text(
                      categoryLabel(l10n, category),
                      style: text.titleSmall!.copyWith(color: colors.text),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// "Today" or the IST date the entry is saved under; a tap opens the calendar.
class _DateRow extends ConsumerWidget {
  const _DateRow({required this.at, required this.onTap});

  final DateTime? at;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final day = at ?? now;
    final value = istDay(day) == istDay(now)
        ? l10n.addToday
        : formatIstDate(day);
    return _Pill(
      key: const ValueKey('add-date'),
      icon: Icons.calendar_today_outlined,
      value: value,
      semantics: '${l10n.addDate}: $value',
      onTap: onTap,
    );
  }
}

/// A rounded button under the amount: an icon and what it is set to.
class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.icon,
    required this.value,
    required this.onTap,
    this.semantics,
  });

  final IconData icon;
  final String value;
  final String? semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      label: semantics ?? value,
      excludeSemantics: true,
      child: FincyCard(
        radius: Radii.pill,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: Sizes.tileIcon, color: colors.text2),
                const SizedBox(width: Space.s8),
                Flexible(
                  child: Text(
                    value,
                    style: Theme.of(
                      context,
                    ).textTheme.titleSmall!.copyWith(color: colors.text),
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

/// The name and note of an entry. Done hands both back; dismissing the sheet
/// keeps what was there.
class _DetailsForm extends StatefulWidget {
  const _DetailsForm({required this.details});

  final ({String name, String note}) details;

  @override
  State<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends State<_DetailsForm> {
  late final _name = TextEditingController(text: widget.details.name);
  late final _note = TextEditingController(text: widget.details.note);

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('add-name'),
          controller: _name,
          autofocus: true,
          maxLength: _maxName,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: l10n.addNameLabel),
        ),
        TextField(
          key: const ValueKey('add-note'),
          controller: _note,
          maxLength: _maxNote,
          minLines: 1,
          maxLines: AddTokens.noteLines,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l10n.addNoteLabel),
        ),
        const SizedBox(height: Space.s8),
        FincyButton(
          key: const ValueKey('add-details-done'),
          label: l10n.addDetailsDone,
          onPressed: () => Navigator.pop(context, (
            name: _name.text.trim(),
            note: _note.text.trim(),
          )),
        ),
      ],
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onKeys,
    required this.onBackspace,
    required this.backspaceLabel,
  });

  final ValueChanged<String> onKeys;
  final VoidCallback onBackspace;
  final String backspaceLabel;

  @override
  Widget build(BuildContext context) {
    Widget key(String label) => _Key(
      key: ValueKey('key-$label'),
      semantics: label,
      onTap: () => onKeys(label),
      child: Text(label, style: Theme.of(context).textTheme.titleLarge),
    );
    final rows = [
      [key('1'), key('2'), key('3')],
      [key('4'), key('5'), key('6')],
      [key('7'), key('8'), key('9')],
      [
        key('00'),
        key('0'),
        _Key(
          key: const ValueKey('key-back'),
          semantics: backspaceLabel,
          onTap: onBackspace,
          child: const Icon(Icons.backspace_outlined),
        ),
      ],
    ];
    return Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: Space.s8),
          Row(
            children: [
              for (var c = 0; c < rows[r].length; c++) ...[
                if (c > 0) const SizedBox(width: Space.s8),
                Expanded(child: rows[r][c]),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    super.key,
    required this.semantics,
    required this.onTap,
    required this.child,
  });

  final String semantics;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: FincyCard(
        radius: Radii.card,
        onTap: onTap,
        child: SizedBox(
          height: AddTokens.keyHeight,
          child: Center(child: child),
        ),
      ),
    );
  }
}
