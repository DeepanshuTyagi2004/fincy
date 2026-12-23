import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/subcategories.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/sorting_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txinbox_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_card.dart';
import '../categories/category_editor.dart';
import '../categories/category_search.dart';
import '../transaction/category_sheet.dart';
import '../transaction/entry_display.dart';
import 'question_when.dart';

/// The back of a Home question card: a back button, search, the four likely
/// categories as chips (the guess selected), "New category" and "More", and
/// the "every {payee} payment" switch (hidden with no payee). Tapping a chip
/// answers with the switch value; the back button changes nothing.
class CompactCategoryBack extends ConsumerStatefulWidget {
  const CompactCategoryBack({
    super.key,
    required this.question,
    required this.now,
    required this.always,
    required this.onScope,
    required this.onBack,
    required this.onAnswer,
  });

  final CategoryQuestion question;

  /// For "Today" and "Yesterday" in the payment line.
  final DateTime now;

  /// The switch: every payment of the payee, not just this one.
  final bool always;
  final ValueChanged<bool> onScope;
  final VoidCallback onBack;
  final void Function(String category, bool always) onAnswer;

  @override
  ConsumerState<CompactCategoryBack> createState() =>
      _CompactCategoryBackState();
}

class _CompactCategoryBackState extends ConsumerState<CompactCategoryBack> {
  String _query = '';

  bool get _canRemember => widget.question.rulePattern != null;

  void _answer(String category) =>
      widget.onAnswer(category, widget.always && _canRemember);

  Future<void> _create(String? name) async {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final made = await showCategoryEditor(context, initialName: name);
    if (made == null) return;
    // The card flies off behind the sheet only once the sheet is gone.
    await sheetClosed(reduced: reduced);
    _answer(made.id);
  }

  Future<void> _more() async {
    final q = widget.question;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final choice = await showCategorySheet(
      context,
      q.shown,
      guess: q.guess,
      always: widget.always,
    );
    if (choice == null) return;
    await sheetClosed(reduced: reduced);
    widget.onScope(choice.always);
    widget.onAnswer(choice.category, choice.always);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final q = widget.question;
    final payee = q.shown.payeeLabelText(l10n);
    final name = _query.trim();
    // Loads the user's own subcategories and rebuilds with their names.
    ref.watch(customSubcategoriesProvider);
    // A sorted payment's own category is offered with its subcategory: the
    // plain one would wipe it from the payee's rule.
    final sorted = q.shown.shownSubcategory == null ? null : q.shown.pick;
    final shown = name.isEmpty
        ? [
            for (final c in q.likely)
              sorted != null && c == q.shown.category ? sorted : c,
          ]
        : matchCategories(
            l10n,
            name,
            limit: _matchLimit,
            order: ref.watch(categoryOrderProvider),
            subcategories: true,
          );
    final creates = name.isNotEmpty && !hasExactCategory(l10n, name);
    // A subcategory's label is long: its chip takes a whole row.
    final chips = <_Chip>[
      for (final c in shown)
        _Chip(
          key: ValueKey('back-chip-$c'),
          icon: categoryIcon(c),
          label: categoryLabel(l10n, c),
          selected: c == q.guess || c == sorted,
          wide: splitPick(c).subcategory != null,
          onTap: () => _answer(c),
        ),
      if (creates)
        _Chip(
          key: const ValueKey('back-create'),
          icon: Icons.add_rounded,
          label: l10n.categoryCreateFromSearch(name),
          accent: true,
          onTap: () => _create(name),
        ),
    ];
    final rows = <List<_Chip>>[];
    for (final chip in chips) {
      final last = rows.lastOrNull;
      if (last != null && last.length == 1 && !last.first.wide && !chip.wide) {
        last.add(chip);
      } else {
        rows.add([chip]);
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const ValueKey('back-button'),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: widget.onBack,
              icon: const Icon(Icons.arrow_back_rounded),
              constraints: const BoxConstraints(
                minWidth: Space.minTarget,
                minHeight: Space.minTarget,
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.justPaidWhatWas(payee),
                    style: text.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    l10n.justPaidBackSubtitle(
                      AmountMask.of(context)
                          ? maskedAmount
                          : formatRupees(q.shown.amount, sign: q.shown.sign),
                      questionWhen(l10n, q.shown.occurredAt, widget.now),
                    ),
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s12),
        _Search(onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: Space.s12),
        for (final row in rows) ...[
          Row(
            children: [
              Expanded(child: row.first),
              if (!row.first.wide) ...[
                const SizedBox(width: Space.s8),
                Expanded(child: row.length > 1 ? row[1] : const SizedBox()),
              ],
            ],
          ),
          const SizedBox(height: Space.s8),
        ],
        if (name.isEmpty)
          Row(
            children: [
              Expanded(
                child: _Action(
                  key: const ValueKey('back-new'),
                  icon: Icons.add_rounded,
                  label: l10n.categoryNew,
                  accent: true,
                  onTap: () => _create(null),
                ),
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: _Action(
                  key: const ValueKey('back-more'),
                  icon: Icons.more_horiz_rounded,
                  label: l10n.justPaidMore,
                  onTap: _more,
                ),
              ),
            ],
          ),
        if (_canRemember)
          MergeSemantics(
            child: InkWell(
              key: const ValueKey('back-scope'),
              onTap: () => widget.onScope(!widget.always),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: SortingTokens.switchRowHeight,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.justPaidUseForEvery(payee),
                        style: text.bodyMedium!.copyWith(color: colors.text2),
                      ),
                    ),
                    Switch(value: widget.always, onChanged: widget.onScope),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Matches shown while typing.
const _matchLimit = 3;

/// A category chip: lit, 44 dp, icon and name; [selected] is the teal style.
class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.accent = false,
    this.wide = false,
  });

  final bool wide;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final color = accent ? colors.accent : null;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: FincyCard(
        radius: SortingTokens.chipRadius,
        selected: selected,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: SortingTokens.chipHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: SortingTokens.chipIcon,
                  color: color ?? (selected ? colors.accent : colors.text2),
                ),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Text(
                    label,
                    // A wide chip wraps as far as it needs.
                    maxLines: wide ? null : 1,
                    overflow: wide ? null : TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge!.copyWith(color: color),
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

/// "+ New category" and "··· More": a lit pill in a 48 dp target.
class _Action extends StatelessWidget {
  const _Action({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final color = accent ? colors.accent : colors.text;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: FincyCard(
        radius: Radii.pill,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: SortingTokens.pillIcon, color: color),
                const SizedBox(width: Space.s4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge!.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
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

/// The lit search field of the back.
class _Search extends StatelessWidget {
  const _Search({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(TxInboxTokens.searchRadius),
      borderSide: BorderSide(color: colors.bg.withValues(alpha: 0)),
    );
    return FincyCard(
      radius: TxInboxTokens.searchRadius,
      child: TextField(
        key: const ValueKey('back-search'),
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: l10n.categorySearchHint,
          prefixIcon: Icon(Icons.search_rounded, color: colors.text3),
          border: field,
          enabledBorder: field,
          focusedBorder: field.copyWith(
            borderSide: BorderSide(color: colors.accent),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: Space.s12),
        ),
      ),
    );
  }
}
