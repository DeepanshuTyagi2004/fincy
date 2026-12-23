import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_segmented.dart';
import '../categories/category_picker.dart';
import '../transaction/entry_display.dart';

/// The back of the Full view card: the whole category picker inside the card.
/// A back button and title, a search field, "Always for {payee}" / "Just this
/// payment" with its note (no payee, no choice), every category as a row with
/// a radio (Fincy's guess marked, in the order of the user's own use, their
/// own categories in a pill row under the search), "Create “…”" for a search with no exact
/// match, and "New category" last. A pick calls [onPick].
class FullCategoryBack extends StatefulWidget {
  const FullCategoryBack({
    super.key,
    required this.question,
    required this.always,
    required this.onScope,
    required this.onBack,
    required this.onPick,
    this.sorted,
  });

  /// The pick a sorted payment has, marked as current in place of the guess.
  final String? sorted;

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
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final q = widget.question;
    final shown = q.shown;
    final payee = shown.payeeLabelText(l10n);
    final canRemember = q.rulePattern != null;
    return OpenCategory(
      current: widget.sorted ?? q.guess,
      child: FincyCard(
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
                        Text(
                          l10n.justPaidWhatWas(payee),
                          style: text.titleLarge,
                        ),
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
              CategorySearchField(
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: Space.s12),
              CustomCategoryPills(
                current: widget.sorted ?? q.guess,
                query: _query,
                onPick: widget.onPick,
              ),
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
              CategoryRows(
                current: widget.sorted ?? q.guess,
                guess: q.guess,
                query: _query,
                onPick: widget.onPick,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
