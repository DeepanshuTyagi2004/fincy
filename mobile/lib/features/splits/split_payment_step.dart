import 'package:fincy_engine/fincy_engine.dart'
    show Direction, LedgerClass, LedgerEntry, Paise;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/day_heading.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/search_field.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_segmented.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';
import 'payment_suggestions.dart' show canSplitOrSettle;
import 'split_date_row.dart' show splitDateText;
import '../../widgets/fincy_button.dart';
import '../linked/open_payment_body.dart';

/// How far back the Payment step looks, in days.
const int splitPaymentDays = 30;

/// The most payments the list draws; the search still covers all of them.
const int _maxRows = 30;

/// The payments the user can still split: debits of the last
/// [splitPaymentDays] days that count as spending (no transfer, nothing the
/// user excluded) and are not in a split, a settle-up or a linked group yet,
/// newest first.
List<LedgerEntry> splittablePayments(List<LedgerEntry> ledger, DateTime now) {
  final since = now.subtract(const Duration(days: splitPaymentDays));
  return [
    for (final e in ledger)
      if (canSplitOrSettle(e, direction: Direction.debit) &&
          e.ledgerClass == LedgerClass.spend &&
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
    // The choice sits on top: the list can be long.
    final modes = FincySegmented(
      keyPrefix: 'split-pay-mode',
      labels: [l10n.splitPayModePick, l10n.splitPayModeEnter],
      selected: widget.manual ? 1 : 0,
      onChanged: (i) {
        if ((i == 1) != widget.manual) widget.onManual(i == 1);
      },
    );
    if (widget.manual) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.s24),
          modes,
          const SizedBox(height: Space.s16),
          widget.amountField,
          const SizedBox(height: Space.s12),
          widget.noteField,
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
        modes,
        const SizedBox(height: Space.s16),
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s12),
          child: FincySearchField(
            fieldKey: const ValueKey('split-pay-search'),
            controller: _query,
            hint: l10n.splitPaySearch,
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
        for (final entries in _byDay(shown)) ...[
          FincyCard(
            padding: FincyCard.inset,
            // A shade up from the sheet it lies on.
            style: LitStyle(
              top: colors.surface2,
              bottom: colors.surface2,
              ring: colors.litCard.ring,
              edge: colors.litCard.edge,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DayHeading(
                  day: istDay(entries.first.occurredAt),
                  now: DateTime.utc(
                    widget.today.year,
                    widget.today.month,
                    widget.today.day,
                  ),
                  total: formatRupees(
                    Paise(
                      entries.fold(0, (sum, e) => sum + e.paidAmount.value),
                    ),
                  ),
                ),
                for (final e in entries)
                  _PaymentRow(
                    entry: e,
                    today: widget.today,
                    selected: e.id == widget.selectedTxnId,
                    onTap: () => widget.onPick(e),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Space.s8),
        ],
      ],
    );
  }
}

/// [shown] split into runs of the same IST day, in order.
List<List<LedgerEntry>> _byDay(List<LedgerEntry> shown) {
  final days = <DateTime, List<LedgerEntry>>{};
  for (final e in shown) {
    (days[istDay(e.occurredAt)] ??= []).add(e);
  }
  return days.values.toList();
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
    final large = stackButtons(context);
    final row = OpenPaymentBody(
      key: ValueKey('split-pay-open-${entry.id}'),
      id: entry.id,
      label: '$payee, $when, ${formatRupees(paid)}',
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
                flex: 2,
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
                    if (large) AmountText(paid),
                  ],
                ),
              ),
              if (!large) ...[
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: AmountText(paid),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Row(
      children: [
        Expanded(child: row),
        // The button chooses it; the row opens it, as everywhere (#236).
        Semantics(
          selected: selected,
          child: FincyButton(
            key: ValueKey('split-pay-row-${entry.id}'),
            kind: FincyButtonKind.text,
            expand: false,
            icon: selected ? Icons.check_rounded : null,
            label: l10n.justPaidSplit,
            onPressed: onTap,
          ),
        ),
      ],
    );
  }
}
