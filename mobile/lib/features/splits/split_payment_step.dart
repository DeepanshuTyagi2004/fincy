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
import '../../widgets/fincy_chip.dart';
import '../../widgets/fincy_date_picker.dart';
import '../../widgets/search_field.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_segmented.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';
import 'payment_suggestions.dart' show canSplitOrSettle;
import 'split_date_row.dart' show splitDateText;
import '../../widgets/fincy_button.dart';
import '../../widgets/reveal.dart';
import '../linked/open_payment_body.dart';

/// Payments drawn at first, and added each time the list is scrolled near its
/// end. The search and the dates always cover all of them.
const int splitPaymentPage = 30;

/// How near the end of the list the next page is added.
const double _pageAhead = 800;

/// Every payment the user can still split, however old: debits that count as
/// spending (no transfer, nothing the user excluded) and are not in a split, a
/// settle-up or a linked group yet, newest first.
List<LedgerEntry> splittablePayments(List<LedgerEntry> ledger) {
  return [
    for (final e in ledger)
      if (canSplitOrSettle(e, direction: Direction.debit) &&
          e.ledgerClass == LedgerClass.spend)
        e,
  ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
}

/// The Payment step: find a payment by payee or dates and pick it (one tap),
/// or switch to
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
  DateTimeRange? _range;
  int _rows = splitPaymentPage;

  /// The sheet this list scrolls in.
  ScrollPosition? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = Scrollable.maybeOf(context)?.position;
    if (identical(scroll, _scroll)) return;
    _scroll?.removeListener(_more);
    _scroll = scroll?..addListener(_more);
  }

  @override
  void dispose() {
    _scroll?.removeListener(_more);
    _query.dispose();
    super.dispose();
  }

  void _more() {
    if (_rows < _matches && _scroll!.extentAfter < _pageAhead) {
      setState(() => _rows += splitPaymentPage);
    }
  }

  /// How many payments the search and the dates leave.
  int _matches = 0;

  Future<void> _pickDates() async {
    final range = await showFincyDateRangePicker(
      context,
      today: widget.today,
      initial: _range,
    );
    if (range != null && mounted) {
      setState(() {
        _range = range;
        _rows = splitPaymentPage;
      });
    }
  }

  bool _inRange(LedgerEntry e) {
    final range = _range;
    if (range == null) return true;
    final day = istDay(e.occurredAt);
    return !day.isBefore(range.start) && !day.isAfter(range.end);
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
    final matches = [
      for (final e in all ?? const <LedgerEntry>[])
        if (_inRange(e) &&
            (query.isEmpty ||
                e.payeeLabelText(l10n).toLowerCase().contains(query)))
          e,
    ];
    _matches = matches.length;
    final days = _byDay(matches);
    final range = _range;
    String day(DateTime d) => splitDateText(l10n, d, widget.today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s24),
        modes,
        const SizedBox(height: Space.s16),
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s12),
          child: Row(
            children: [
              Expanded(
                child: FincySearchField(
                  fieldKey: const ValueKey('split-pay-search'),
                  controller: _query,
                  hint: l10n.splitPaySearch,
                  onChanged: (_) => setState(() => _rows = splitPaymentPage),
                ),
              ),
              IconButton(
                key: const ValueKey('split-pay-dates'),
                tooltip: l10n.settleDates,
                isSelected: range != null,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: Space.minTarget,
                  height: Space.minTarget,
                ),
                alignment: AlignmentDirectional.centerEnd,
                icon: const Icon(Icons.calendar_today_outlined),
                onPressed: _pickDates,
              ),
            ],
          ),
        ),
        Reveal(
          child: range == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(bottom: Space.s12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FincyChip(
                      key: const ValueKey('split-pay-dates-clear'),
                      icon: Icons.close_rounded,
                      label: DateUtils.isSameDay(range.start, range.end)
                          ? day(range.start)
                          : '${day(range.start)} – ${day(range.end)}',
                      semanticsLabel: l10n.splitPayClearDates,
                      selected: true,
                      onTap: () => setState(() {
                        _range = null;
                        _rows = splitPaymentPage;
                      }),
                    ),
                  ),
                ),
        ),
        Reveal(
          child: all == null || matches.isNotEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(bottom: Space.s8),
                  child: Text(
                    all.isEmpty ? l10n.splitPayNone : l10n.splitSearchNoMatch,
                    style: text.bodyMedium!.copyWith(color: colors.text2),
                  ),
                ),
        ),
        for (final entries in _page(days, _rows)) ...[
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

/// The first of [days] that hold [rows] payments. A day is never cut, so its
/// total is always the whole day's.
Iterable<List<LedgerEntry>> _page(
  List<List<LedgerEntry>> days,
  int rows,
) sync* {
  var drawn = 0;
  for (final day in days) {
    if (drawn >= rows) return;
    yield day;
    drawn += day.length;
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
