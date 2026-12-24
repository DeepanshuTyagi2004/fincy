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
import '../../app/theme/fincy_type.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/popup_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_toggle.dart';
import '../../widgets/silk.dart';
import '../categories/category_editor.dart';
import '../categories/category_search.dart';
import '../sorting/question_when.dart';
import '../transaction/category_sheet.dart';
import '../transaction/entry_display.dart';
import '../linked/open_payment_body.dart';

/// The popup's header: still silk in [pigment] with [children] in dark ink.
/// The popup must open fast, so it never moves.
class PopupSilk extends StatelessWidget {
  const PopupSilk({super.key, required this.pigment, required this.children});

  final Pigment pigment;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(Radii.card),
    child: Silk(
      pigment: pigment,
      cover: true,
      animate: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: double.infinity,
          minHeight: PopupTokens.headerHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: DefaultTextStyle.merge(
            style: FincyType.body.copyWith(color: Pigments.onBright),
            child: IconTheme.merge(
              data: const IconThemeData(color: Pigments.onBright),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// "What was it for?": one tap on a tile saves the answer.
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
          pigment: Pigments.plain,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.appName,
                    style: FincyType.heading.copyWith(color: Pigments.onBright),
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
                    style: FincyType.n60.copyWith(color: Pigments.onBright),
                  ),
                ),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.justPaidWhatWas(payee),
                    style: FincyType.heading.copyWith(color: Pigments.onBright),
                  ),
                ),
                Text(
                  questionWhen(l10n, q.shown.occurredAt, widget.now),
                  style: FincyType.s.copyWith(
                    color: Pigments.onBright.withValues(
                      alpha: FirstRunTokens.silkSoft,
                    ),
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
            return Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                for (final c in shown)
                  SizedBox(
                    // A subcategory's label is long: it takes a whole row.
                    width: splitPick(c).subcategory != null
                        ? box.maxWidth
                        : width,
                    child: _Tile(
                      key: ValueKey('back-chip-$c'),
                      icon: categoryIcon(c),
                      category: splitPick(c).category,
                      label: categoryLabel(l10n, c),
                      selected: c == q.guess || c == sorted,
                      onTap: () => _answer(c),
                    ),
                  ),
                if (creates)
                  SizedBox(
                    width: box.maxWidth,
                    child: _Tile(
                      key: const ValueKey('back-create'),
                      icon: Icons.add_rounded,
                      label: l10n.categoryCreateFromSearch(name),
                      onTap: () => _create(name),
                    ),
                  ),
              ],
            );
          },
        ),
        if (name.isEmpty)
          Wrap(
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
  });

  final IconData icon;
  final String label;
  final String? category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      selected: selected,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
