import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_row.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';

/// What the transaction "More" sheet can start.
enum MoreAction {
  changeCategory,
  split,
  markTransfer,
  notTransfer,
  looksRight,
  notPayment,
  editEntry,
  deleteEntry,
  samePayment,
  notSamePayment,
}

/// The transaction "More" action list (a sheet: decision #75 keeps it one).
/// Resolves with the chosen action, or null when dismissed.
/// A [transfer] offers "Not a self-transfer" ("Not a card bill" for a
/// [cardBill]) and no category, as no total would show it; any other payment
/// offers "Mark as self-transfer". [splitLabel] adds the split action, null
/// when the payment can have none. [unsure] adds "Looks right", or [looksRightLabel]
/// when given (a held guess confirms in words about its direction). A
/// [manual] entry (added by hand) adds "Delete entry" (#202) and, unless it is
/// the [cashPart] of a split, "Edit name and note". [canExclude] adds "Not a
/// payment", so a row the user confirmed by mistake can still be taken out.
/// Anything but a cash part offers "Same as another payment", and one with
/// [copies] linked to it also "Not the same payment". The payment heads the
/// sheet; the main actions are tiles two by two, the others rows.
Future<MoreAction?> showMoreSheet(
  BuildContext context, {
  required LedgerEntry entry,
  required bool transfer,
  required bool unsure,
  bool cardBill = false,
  String? splitLabel,
  String? looksRightLabel,
  bool manual = false,
  bool cashPart = false,
  bool copies = false,
  bool canExclude = false,
}) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<MoreAction>(
    context,
    title: l10n.splitsMoreTitle,
    builder: (sheet) {
      void pick(MoreAction action) => Navigator.of(sheet).pop(action);
      final main = [
        if (manual && !cashPart)
          (Icons.edit_outlined, l10n.txnEditEntry, MoreAction.editEntry),
        if (!transfer)
          (
            Icons.sell_outlined,
            l10n.txnChangeCategory,
            MoreAction.changeCategory,
          ),
        if (splitLabel != null)
          (Icons.call_split_rounded, splitLabel, MoreAction.split),
        if (!cashPart)
          (Icons.add_link_rounded, l10n.txnSamePayment, MoreAction.samePayment),
      ];
      // A cash part is counted with its payment (#203).
      final rows = [
        if (!cashPart)
          (
            Icons.swap_vert_rounded,
            !transfer
                ? l10n.txnMarkTransfer
                : cardBill
                ? l10n.txnNotCardBill
                : l10n.txnNotTransfer,
            transfer ? MoreAction.notTransfer : MoreAction.markTransfer,
          ),
        if (unsure)
          (
            Icons.check_circle_outline_rounded,
            looksRightLabel ?? l10n.txnLooksRight,
            MoreAction.looksRight,
          ),
        if (canExclude)
          (
            Icons.visibility_off_outlined,
            l10n.txnNotPayment,
            MoreAction.notPayment,
          ),
        if (copies)
          (
            Icons.link_off_rounded,
            l10n.txnNotSamePayment,
            MoreAction.notSamePayment,
          ),
        if (manual)
          (
            Icons.delete_outline_rounded,
            l10n.txnDeleteEntry,
            MoreAction.deleteEntry,
          ),
      ];
      final colors = sheet.fincyColors;
      // Two tiles to a line, one at large text so no word breaks.
      final across = stackButtons(sheet) ? 1 : 2;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Its details are the page under this sheet.
          InkWell(
            onTap: () => Navigator.of(sheet).pop(),
            child: _Payment(entry: entry),
          ),
          const SizedBox(height: Space.s12),
          for (var i = 0; i < main.length; i += across) ...[
            if (i > 0) const SizedBox(height: Space.s8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = i; j < i + across; j++) ...[
                    if (j > i) const SizedBox(width: Space.s8),
                    Expanded(
                      child: j < main.length
                          ? _Tile(
                              icon: main[j].$1,
                              label: main[j].$2,
                              onTap: () => pick(main[j].$3),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: Space.s8),
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, color: colors.line),
            ListRow(
              leading: Icon(
                row.$1,
                color: row.$3 == MoreAction.deleteEntry ? colors.danger : null,
              ),
              title: row.$2,
              titleMaxLines: null,
              titleColor: row.$3 == MoreAction.deleteEntry
                  ? colors.danger
                  : null,
              onTap: () => pick(row.$3),
            ),
          ],
        ],
      );
    },
  );
}

/// The payment the actions are about.
class _Payment extends StatelessWidget {
  const _Payment({required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final amount = AmountText(
      entry.amount,
      size: AmountSize.large,
      alignment: stackButtons(context)
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
    );
    // At large text the amount goes under the name, so the name is not cut.
    final large = stackButtons(context);
    return Row(
      children: [
        ExcludeSemantics(child: TxnTile(entry: entry)),
        const SizedBox(width: Space.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.payeeLabelText(l10n),
                maxLines: Sizes.payeeMaxLines,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium,
              ),
              Text(
                formatIstDate(entry.occurredAt),
                style: text.bodySmall!.copyWith(
                  color: context.fincyColors.soft,
                ),
              ),
              if (large) amount,
            ],
          ),
        ),
        if (!large) ...[
          const SizedBox(width: Space.s12),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width / 2 - Space.screen,
            ),
            child: amount,
          ),
        ],
      ],
    );
  }
}

/// One main action: its icon over its words.
class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.fincyColors.press,
    borderRadius: BorderRadius.circular(Radii.control),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.control),
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(height: Space.s24),
            Text(label, style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
      ),
    ),
  );
}
