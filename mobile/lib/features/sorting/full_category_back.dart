import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txinbox_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/list_row.dart';
import '../categories/category_editor.dart';
import '../categories/category_search.dart';
import '../transaction/entry_display.dart';

/// The back of the Full view card: the whole category picker inside the card.
/// A back button and title, a search field, "Always for {payee}" / "Just this
/// payment" with its note (no payee, no choice), every category as a row with
/// a radio (Fincy's guess marked), "Create “…”" for a search with no exact
/// match, and "New category" last. A pick calls [onPick].
class FullCategoryBack extends StatefulWidget {
  const FullCategoryBack({
    super.key,
    required this.question,
    required this.always,
    required this.onScope,
    required this.onBack,
    required this.onPick,
  });

  final CategoryQuestion question;

  /// The scope switch: every payment to the payee (true) or this one.
  final bool always;
  final ValueChanged<bool> onScope;
  final VoidCallback onBack;
  final ValueChanged<String> onPick;

  @override
  State<FullCategoryBack> createState() => _FullCategoryBackState();
}

class _FullCategoryBackState extends State<FullCategoryBack> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _create(String? initialName) async {
    final made = await showCategoryEditor(context, initialName: initialName);
    if (made != null && mounted) widget.onPick(made.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final q = widget.question;
    final shown = q.shown;
    final payee = shown.payeeLabelText(l10n);
    final canRemember = q.rulePattern != null;
    final name = _query.trim();
    final field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(TxInboxTokens.searchRadius),
      borderSide: BorderSide(color: colors.bg.withValues(alpha: 0)),
    );
    return FincyCard(
      padding: const EdgeInsets.all(Space.s16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Semantics(
                  button: true,
                  label: l10n.budgetNewBack,
                  excludeSemantics: true,
                  onTap: widget.onBack,
                  child: FincyCard(
                    key: const ValueKey('full-back-button'),
                    radius: Radii.pill,
                    onTap: widget.onBack,
                    child: const SizedBox.square(
                      dimension: Space.minTarget,
                      child: Icon(Icons.arrow_back_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.justPaidWhatWas(payee), style: text.titleLarge),
                      Text(
                        l10n.categorySheetFor(
                          payee,
                          formatRupees(shown.amount, sign: shown.sign),
                          formatIstDate(shown.occurredAt),
                        ),
                        style: text.bodySmall!.copyWith(color: colors.text2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            FincyCard(
              radius: TxInboxTokens.searchRadius,
              child: TextField(
                key: const ValueKey('full-search'),
                controller: _controller,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: l10n.categorySearchHint,
                  prefixIcon: Icon(Icons.search_rounded, color: colors.text3),
                  border: field,
                  enabledBorder: field,
                  focusedBorder: field.copyWith(
                    borderSide: BorderSide(color: colors.accent),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: Space.s12,
                  ),
                ),
              ),
            ),
            const SizedBox(height: Space.s12),
            if (canRemember) ...[
              FincySegmented(
                keyPrefix: 'full-scope',
                labels: [
                  l10n.txnCategoryAlways(payee),
                  l10n.txnCategoryJustThis,
                ],
                selected: widget.always ? 0 : 1,
                onChanged: (i) => widget.onScope(i == 0),
              ),
              const SizedBox(height: Space.s8),
            ],
            Text(
              !canRemember
                  ? l10n.txnCategorySheetNoteNoPayee
                  : widget.always
                  ? l10n.txnCategorySheetNote(payee)
                  : l10n.txnCategorySheetNoteOne,
              style: text.bodySmall!.copyWith(color: colors.text3),
            ),
            const SizedBox(height: Space.s8),
            for (final category in matchCategories(l10n, _query))
              ListRow(
                key: ValueKey('full-cat-$category'),
                icon: categoryIcon(category),
                iconColor: categoryColor(context, category),
                title: categoryLabel(l10n, category),
                subtitle: category == q.guess ? l10n.categoryFincysGuess : null,
                trailing: category == q.guess
                    ? Icon(Icons.radio_button_checked, color: colors.accent)
                    : Icon(Icons.radio_button_unchecked, color: colors.text3),
                onTap: () => widget.onPick(category),
              ),
            if (name.isEmpty)
              ListRow(
                key: const ValueKey('full-cat-new'),
                icon: Icons.add_rounded,
                title: l10n.categoryNew,
                onTap: () => _create(null),
              )
            else if (!hasExactCategory(l10n, name))
              ListRow(
                key: const ValueKey('full-cat-create'),
                icon: Icons.add_rounded,
                title: l10n.categoryCreateFromSearch(name),
                onTap: () => _create(name),
              ),
          ],
        ),
      ),
    );
  }
}
