import 'package:fincy_engine/fincy_engine.dart'
    show Direction, LedgerClass, LedgerEntry;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/section_header.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';
import 'split_date_row.dart' show splitDateText;

/// How far back the Payment step looks, in days.
const int splitPaymentDays = 30;

/// The most payments the list draws; the search still covers all of them.
const int _maxRows = 30;

/// The payments the user can still split: debits of the last
/// [splitPaymentDays] days that count as spending (no transfer, nothing the
/// user excluded) and are not in a split yet, newest first.
List<LedgerEntry> splittablePayments(List<LedgerEntry> ledger, DateTime now) {
  final since = now.subtract(const Duration(days: splitPaymentDays));
  return [
    for (final e in ledger)
      if (e.direction == Direction.debit &&
          e.ledgerClass == LedgerClass.spend &&
          !e.excluded &&
          e.splitId == null &&
          e.settlementId == null &&
          !e.occurredAt.isBefore(since))
        e,
  ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
}

/// The Payment step: search and pick a recent payment (one tap), or switch to
/// typing an amount and an optional note by hand. [payments] is null while the
/// ledger loads. [amountField] and [noteField] belong to the form.
class SplitPaymentStep extends StatefulWidget {
  const SplitPaymentStep({
    super.key,
    required this.payments,
    required this.selectedTxnId,
    required this.onPick,
    required this.manual,
    required this.onManual,
    required this.amountField,
    required this.noteField,
    required this.today,
  });

  final List<LedgerEntry>? payments;
  final int? selectedTxnId;
  final ValueChanged<LedgerEntry> onPick;

  /// Whether the amount is typed by hand instead of picked.
  final bool manual;
  final ValueChanged<bool> onManual;
  final Widget amountField;
  final Widget noteField;

  /// Today (IST), for the dates in the list.
  final DateTime today;

  @override
  State<SplitPaymentStep> createState() => _SplitPaymentStepState();
}

class _SplitPaymentStepState extends State<SplitPaymentStep> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    if (widget.manual) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.s24),
          widget.amountField,
          const SizedBox(height: Space.s12),
          widget.noteField,
          const SizedBox(height: Space.s12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionChip(
              key: const ValueKey('split-pay-list-mode'),
              avatar: const Icon(Icons.list_rounded),
              label: Text(l10n.splitPayPick),
              onPressed: () => widget.onManual(false),
            ),
          ),
        ],
      );
    }
    final query = _query.text.trim().toLowerCase();
    final all = widget.payments;
    final shown = all == null
        ? const <LedgerEntry>[]
        : [
            for (final e in all)
              if (query.isEmpty ||
                  e.payeeLabelText(l10n).toLowerCase().contains(query))
                e,
          ].take(_maxRows).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s24),
        SectionHeader(title: l10n.splitPayRecent),
        const SizedBox(height: Space.s12),
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s12),
          child: TextField(
            key: const ValueKey('split-pay-search'),
            controller: _query,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: l10n.splitPaySearch,
              prefixIcon: const Icon(Icons.search_rounded),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (all != null && shown.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s8),
            child: Text(
              all.isEmpty ? l10n.splitPayNone : l10n.splitSearchNoMatch,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
          ),
        for (final e in shown)
          _PaymentRow(
            entry: e,
            today: widget.today,
            selected: e.id == widget.selectedTxnId,
            onTap: () => widget.onPick(e),
          ),
        const SizedBox(height: Space.s12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ActionChip(
            key: const ValueKey('split-pay-manual'),
            avatar: const Icon(Icons.edit_outlined),
            label: Text(l10n.splitPayEnterAmount),
            onPressed: () => widget.onManual(true),
          ),
        ),
      ],
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({
    required this.entry,
    required this.today,
    required this.selected,
    required this.onTap,
  });

  final LedgerEntry entry;
  final DateTime today;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final payee = entry.payeeLabelText(l10n);
    final when = splitDateText(l10n, istDay(entry.occurredAt), today);
    final paid = entry.paidAmount;
    return Semantics(
      button: true,
      selected: selected,
      label: '$payee, $when, ${formatRupees(paid)}',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('split-pay-row-${entry.id}'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s4),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: TxnTokens.tile,
                  child: TxnTile(entry: entry),
                ),
                const SizedBox(width: TxnTokens.tileGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        payee,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyLarge,
                      ),
                      Text(
                        when,
                        style: text.bodySmall!.copyWith(color: colors.text2),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.s8),
                AmountText(paid, paise: paid.value % 100 != 0),
                if (selected) ...[
                  const SizedBox(width: Space.s8),
                  Icon(Icons.check_rounded, color: colors.accent),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
