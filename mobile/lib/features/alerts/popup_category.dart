import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/subcategories.dart';
import '../../app/theme/control_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/popup_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/reveal.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/drawer_wrap.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_toggle.dart';
import '../../widgets/silk_panel.dart';
import '../categories/category_editor.dart';
import '../categories/category_search.dart';
import '../categories/subcategory_chips.dart';
import '../categories/subcategory_editor.dart';
import '../sorting/question_when.dart';
import '../transaction/category_sheet.dart';
import '../transaction/entry_display.dart';
import '../linked/open_payment_body.dart';

/// The popup's header: a black and brass card. Its silk starts to flow once
/// the shader is in, so it never holds the popup up.
class PopupSilk extends StatelessWidget {
  const PopupSilk({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SilkPanel(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: PopupTokens.headerHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

/// "What was it for?": one tap on a tile saves the answer, or opens the
/// subcategories of a category that has some right under it.
class PopupCategory extends ConsumerStatefulWidget {
  const PopupCategory({
    super.key,
    required this.question,
    required this.now,
    required this.always,
    required this.onScope,
    required this.onClose,
    required this.onOpen,
    required this.onAnswer,
  });

  final CategoryQuestion question;

  /// For "Today" and "Yesterday" in the payment line.
  final DateTime now;

  /// The switch: every payment of the payee, not just this one.
  final bool always;
  final ValueChanged<bool> onScope;
  final VoidCallback onClose;

  /// Opens the payment itself, in the app.
  final VoidCallback onOpen;
  final void Function(String category, bool always) onAnswer;

  @override
  ConsumerState<PopupCategory> createState() => _PopupCategoryState();
}

class _PopupCategoryState extends ConsumerState<PopupCategory> {
  String _query = '';

  /// The category whose subcategories the user opened, once they [_chose].
  String? _picked;
  bool _chose = false;

  /// The category whose subcategories are open. A sorted payment starts with
  /// its own, so a tap never wipes its subcategory. Not kept from the first
  /// build: the user's own subcategories load after it.
  String? get _open => _chose
      ? _picked
      : widget.question.shown.shownSubcategory == null
      ? null
      : widget.question.shown.category;

  void _toggle(String category) => setState(() {
    _picked = category == _open ? null : category;
    _chose = true;
  });

  bool get _canRemember => widget.question.rulePattern != null;

  void _answer(String category) =>
      widget.onAnswer(category, widget.always && _canRemember);

  Future<void> _create(String? name) async {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final made = await showCategoryEditor(context, initialName: name);
    if (made == null) return;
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
    final q = widget.question;
    final payee = q.shown.payeeLabelText(l10n);
    final name = _query.trim();
    // Loads the user's own subcategories and rebuilds with their names.
    ref.watch(customSubcategoriesProvider);
    final sorted = q.shown.shownSubcategory == null ? null : q.shown.pick;
    final shown = name.isEmpty
        ? q.likely
        : matchCategories(
            l10n,
            name,
            limit: PopupTokens.matches,
            order: ref.watch(categoryOrderProvider),
            subcategories: true,
          );
    final creates = name.isNotEmpty && !hasExactCategory(l10n, name);
    final columns = stackButtons(context)
        ? PopupTokens.largeTextTiles
        : PopupTokens.tiles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopupSilk(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.appName,
                    style: FincyType.heading.copyWith(color: Pigments.onBrass),
                  ),
                ),
                IconButton(
                  key: const ValueKey('back-button'),
                  tooltip: l10n.popupClose,
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: Space.s16),
            PaymentTap(
              key: const ValueKey('popup-open-payment'),
              label: payee,
              onTap: widget.onOpen,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    AmountMask.of(context)
                        ? maskedAmount
                        : formatRupees(q.shown.amount, sign: q.shown.sign),
                    style: FincyType.askAmount.copyWith(
                      color: Pigments.onBrass,
                    ),
                  ),
                ),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.justPaidWhatWas(payee),
                    style: FincyType.heading.copyWith(color: Pigments.onBrass),
                  ),
                ),
                Text(
                  questionWhen(l10n, q.shown.occurredAt, widget.now),
                  style: FincyType.s.copyWith(
                    color: context.fincyColors.askSoft,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: Space.s12),
        TextField(
          key: const ValueKey('back-search'),
          textInputAction: TextInputAction.search,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(hintText: l10n.categorySearchHint),
        ),
        const SizedBox(height: Space.s12),
        LayoutBuilder(
          builder: (context, box) {
            final width = (box.maxWidth - Space.s8 * (columns - 1)) / columns;
            return DrawerWrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              items: [
                for (final c in shown)
                  if (splitPick(c).subcategory == null &&
                      subcategoriesOf(c).isNotEmpty)
                    (
                      item: SizedBox(
                        key: ValueKey('back-item-$c'),
                        width: width,
                        child: _Tile(
                          key: ValueKey('back-chip-$c'),
                          icon: categoryIcon(c),
                          category: c,
                          label: categoryLabel(l10n, c),
                          selected: c == (_open ?? q.guess),
                          expanded: c == _open,
                          onTap: () => _toggle(c),
                        ),
                      ),
                      drawer: c == _open
                          ? SubcategoryChips(
                              category: c,
                              current: sorted,
                              onPick: _answer,
                              onAdd: () => addSubcategory(context, c, _answer),
                            )
                          : null,
                    )
                  else
                    (
                      item: SizedBox(
                        key: ValueKey('back-item-$c'),
                        // A subcategory's label is long: it takes a whole row.
                        width: splitPick(c).subcategory != null
                            ? box.maxWidth
                            : width,
                        child: _Tile(
                          key: ValueKey('back-chip-$c'),
                          icon: categoryIcon(c),
                          category: splitPick(c).category,
                          label: categoryLabel(l10n, c),
                          selected: c == sorted || c == (_open ?? q.guess),
                          onTap: () => _answer(c),
                        ),
                      ),
                      drawer: null,
                    ),
                if (creates)
                  (
                    item: SizedBox(
                      key: const ValueKey('back-item-create'),
                      width: box.maxWidth,
                      child: _Tile(
                        key: const ValueKey('back-create'),
                        icon: Icons.add_rounded,
                        label: l10n.categoryCreateFromSearch(name),
                        onTap: () => _create(name),
                      ),
                    ),
                    drawer: null,
                  ),
              ],
            );
          },
        ),
        Reveal(
          child: name.isNotEmpty
              ? null
              : Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    FincyButton(
                      key: const ValueKey('back-new'),
                      label: l10n.categoryNew,
                      icon: Icons.add_rounded,
                      kind: FincyButtonKind.text,
                      expand: false,
                      onPressed: () => _create(null),
                    ),
                    FincyButton(
                      key: const ValueKey('back-more'),
                      label: l10n.justPaidMore,
                      icon: Icons.more_horiz_rounded,
                      kind: FincyButtonKind.text,
                      expand: false,
                      onPressed: _more,
                    ),
                  ],
                ),
        ),
        if (_canRemember)
          MergeSemantics(
            child: InkWell(
              key: const ValueKey('back-scope'),
              onTap: () => widget.onScope(!widget.always),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Space.minTarget),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.justPaidUseForEvery(payee),
                        style: FincyType.p.copyWith(color: colors.soft),
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    FincyToggle(
                      value: widget.always,
                      onChanged: widget.onScope,
                      label: l10n.justPaidUseForEvery(payee),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A category's icon over its name; [selected] (the guess) is ringed in ink.
class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.category,
    this.selected = false,
    this.expanded,
  });

  final IconData icon;
  final String label;
  final String? category;
  final bool selected;

  /// Whether its subcategories are open; null when it has none.
  final bool? expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      selected: selected,
      expanded: expanded,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: ControlTap(
        onTap: onTap,
        radius: Radii.tile,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.tile),
            border: Border.all(
              color: selected ? colors.text : colors.text.withValues(alpha: 0),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: Space.s8,
              horizontal: Space.s4,
            ),
            child: Column(
              children: [
                FincyAppTile.icon(icon, category: category),
                const SizedBox(height: Space.s4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: FincyType.s.copyWith(color: colors.text),
                ),
                if (expanded != null)
                  Icon(
                    expanded! ? Icons.expand_less : Icons.expand_more,
                    size: ControlTokens.smallIcon,
                    color: colors.soft,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
