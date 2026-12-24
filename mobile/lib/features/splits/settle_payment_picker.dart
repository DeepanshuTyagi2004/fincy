import 'package:fincy_engine/fincy_engine.dart'
    show Direction, LedgerEntry, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart' show ledgerProvider, nowProvider;
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/day_heading.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_check.dart';
import '../../widgets/fincy_date_picker.dart';
import '../../widgets/list_row.dart';
import '../../widgets/reveal.dart';
import '../../widgets/search_field.dart';
import '../../widgets/thread_meter.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';
import '../transactions/transaction_filter.dart';
import 'payment_suggestions.dart';
import 'settle_parts.dart';
import 'split_date_row.dart' show splitDateText;

String _money(int paise) => formatRupees(Paise(paise));

/// "Pick a payment" for a settle-up (#187, spec C), like All transactions:
/// search, date range, category and day cards, with several payments ticked.
/// Returns the ticked payments, or null when closed. Nothing here leaves the
/// phone.
Future<PickedPayments?> showSettlePaymentPicker(
  BuildContext context, {
  required bool receiving,
  required String personName,
  required int target,
  required int otherParts,
  required Set<int> picked,
  Map<int, int> held = const {},
  Map<int, int> amounts = const {},
  bool recorded = false,
}) => showFincyBottomSheet<PickedPayments>(
  context,
  framed: false,
  builder: (_) => SettlePaymentPicker(
    receiving: receiving,
    personName: personName,
    target: target,
    otherParts: otherParts,
    picked: picked,
    held: held,
    amounts: amounts,
    recorded: recorded,
  ),
);

/// The ticked payments; [kept] are those left ticked all along, which keep the
/// amount they already had.
typedef PickedPayments = ({List<LedgerEntry> chosen, Set<int> kept});

class SettlePaymentPicker extends ConsumerStatefulWidget {
  const SettlePaymentPicker({
    super.key,
    required this.receiving,
    required this.personName,
    required this.target,
    required this.otherParts,
    required this.picked,
    this.held = const {},
    this.amounts = const {},
    this.recorded = false,
  });

  /// The user is being paid: received payments are picked; else sent ones.
  final bool receiving;
  final String personName;

  /// Paise to cover, and what parts that are not payments already cover.
  final int target;
  final int otherParts;

  /// The payments already in the parts.
  final Set<int> picked;

  /// What the settle-up being changed already holds of each payment: still
  /// there to use.
  final Map<int, int> held;

  /// The amount each payment in [picked] has now. It stays until the payment
  /// is unticked.
  final Map<int, int> amounts;

  /// Changing the payments of a settle-up already recorded: there is no next
  /// step to add the rest on.
  final bool recorded;

  @override
  ConsumerState<SettlePaymentPicker> createState() =>
      _SettlePaymentPickerState();
}

class _SettlePaymentPickerState extends ConsumerState<SettlePaymentPicker> {
  final _query = TextEditingController();
  late final Set<int> _picked = {...widget.picked};
  late final Map<int, int> _amounts = {...widget.amounts};
  String? _category;
  DateTimeRange? _range;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _toggle(int id) => setState(() {
    _amounts.remove(id);
    if (!_picked.remove(id)) _picked.add(id);
  });

  Future<void> _pickDates() async {
    final range = await showFincyDateRangePicker(
      context,
      today: istDay(ref.read(nowProvider)),
    );
    if (range != null && mounted) setState(() => _range = range);
  }

  int _left(LedgerEntry e) => settleLeftPaise(e) + (widget.held[e.id] ?? 0);

  String _categoryOf(LedgerEntry e) => e.direction == Direction.credit
      ? e.incomeCategory ?? 'other_income'
      : e.pick;

  Future<void> _pickCategory(List<LedgerEntry> pool) async {
    final l10n = AppLocalizations.of(context);
    final categories = {for (final e in pool) _categoryOf(e)};
    final picked = await showFincyBottomSheet<String>(
      context,
      title: l10n.settleFilter,
      builder: (sheet) => Column(
        children: [
          ListRow(
            title: l10n.settleAnyCategory,
            selected: _category == null,
            onTap: () => Navigator.of(sheet).pop(''),
          ),
          for (final c in categories)
            ListRow(
              title: categoryLabel(l10n, c),
              selected: _category == c,
              onTap: () => Navigator.of(sheet).pop(c),
            ),
        ],
      ),
    );
    if (picked != null && mounted) {
      setState(() => _category = picked.isEmpty ? null : picked);
    }
  }

  Widget _row(
    AppLocalizations l10n,
    LedgerEntry e, {
    required String subtitle,
    String keyPrefix = 'settle-pay',
  }) {
    final on = _picked.contains(e.id);
    return ListRow(
      key: ValueKey('$keyPrefix-open-${e.id}'),
      leading: TxnTile(entry: e),
      title: e.payeeLabelText(l10n),
      subtitle: subtitle,
      semanticsLabel: l10n.openPaymentSemantics(
        '${e.payeeLabelText(l10n)}, $subtitle',
      ),
      // The tick chooses it; the row opens it, as everywhere (#236).
      onTap: () => context.push(Routes.txn(e.id)),
      keepChildSemantics: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: AmountText(e.paidAmount)),
          FincyCheck(
            key: ValueKey('$keyPrefix-${e.id}'),
            value: on,
            label: e.payeeLabelText(l10n),
            onChanged: (_) => _toggle(e.id),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final soft = FincyType.s.copyWith(color: colors.soft);
    final now = ref.watch(nowProvider);
    final today = istDay(now);
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    // A payment already in the parts stays in the list to be unticked.
    final pool = [
      for (final e in ledger)
        if (canSettleWith(e, receiving: widget.receiving) ||
            widget.picked.contains(e.id))
          e,
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    var filter = TransactionFilter(query: _query.text);
    if (_range case final range?) {
      filter = filter.withDates(range.start, range.end);
    }
    final shown = [
      for (final e in filterEntries(
        pool,
        filter,
        now,
        categoryName: (c) => categoryLabel(l10n, c),
      ))
        if (_category == null || _categoryOf(e) == _category) e,
    ];
    final narrowed =
        _query.text.trim().isNotEmpty || _range != null || _category != null;
    final suggested = narrowed
        ? const <LedgerEntry>[]
        : suggestPayments(
            ledger,
            receiving: widget.receiving,
            name: widget.personName,
            now: now,
          );
    final days = <DateTime, List<LedgerEntry>>{};
    for (final e in shown) {
      (days[istDay(e.occurredAt)] ??= []).add(e);
    }
    final month = [
      for (final e in pool)
        if (istDay(e.occurredAt).year == today.year &&
            istDay(e.occurredAt).month == today.month)
          e,
    ];
    final monthTotal = month.fold(0, (sum, e) => sum + e.paidAmount.value);
    final monthFree = month.fold(0, (sum, e) => sum + _left(e));
    final chosen = [
      for (final e in pool)
        if (_picked.contains(e.id)) e,
    ];
    final sum = chosen.fold(0, (s, e) => s + (_amounts[e.id] ?? _left(e)));
    final diff = sum + widget.otherParts - widget.target;
    final state = chosen.isEmpty
        ? widget.otherParts > 0
              ? l10n.settleOtherParts(_money(widget.otherParts))
              : l10n.settleTickHint
        : diff < 0
        ? widget.recorded
              ? l10n.settleNotByPayment(_money(-diff))
              : l10n.settleShort(_money(-diff))
        : diff > 0
        ? l10n.settleOver(_money(diff))
        : l10n.settleCovers;
    String why(LedgerEntry e) {
      final when = splitDateText(l10n, istDay(e.occurredAt), today);
      final left = _left(e);
      final reason = left < e.paidAmount.value
          ? l10n.settleLeftToUse(_money(left))
          : matchesPerson(e, widget.personName)
          ? left == widget.target
                ? l10n.settlePickedSuggestExact
                : l10n.settlePickedSuggestName
          : left == widget.target
          ? l10n.settlePickedSuggestExact
          : null;
      return reason == null ? when : '$when · $reason';
    }

    String sub(LedgerEntry e) {
      final left = _left(e);
      return left < e.paidAmount.value
          ? l10n.settleLeftToUse(_money(left))
          : categoryLabel(l10n, _categoryOf(e));
    }

    return FincyBottomSheet(
      title: l10n.settlePickTitle,
      pinned: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: Space.s12,
            children: [
              Text(
                '${_money(sum)} ${l10n.settleChosen}',
                key: const ValueKey('settle-chosen'),
                style: FincyType.heading,
              ),
              Text(l10n.settleToCover(_money(widget.target)), style: soft),
            ],
          ),
          const SizedBox(height: Space.s8),
          ThreadMeter(
            value: widget.target == 0
                ? 0
                : (sum + widget.otherParts) / widget.target,
          ),
          const SizedBox(height: Space.s8),
          Semantics(liveRegion: true, child: Text(state, style: soft)),
          const SizedBox(height: Space.s8),
          FincyButton(
            key: const ValueKey('settle-pick-use'),
            label: chosen.isEmpty
                ? widget.picked.isEmpty
                      ? l10n.settleChoosePayment
                      : l10n.settleBackToParts
                : l10n.settleUse(chosen.length),
            onPressed: chosen.isEmpty && widget.picked.isEmpty
                ? null
                : () => Navigator.of(
                    context,
                  ).pop((chosen: chosen, kept: _amounts.keys.toSet())),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (month.isNotEmpty)
            AskingCard(
              minHeight: 0,
              header: Text(
                widget.receiving
                    ? l10n.settleReceivedIn(
                        monthName(today.month, l10n.localeName),
                      )
                    : l10n.settleSentIn(
                        monthName(today.month, l10n.localeName),
                      ),
                style: FincyType.p.copyWith(color: colors.askInk),
              ),
              title: _money(monthTotal),
              figure: AskFigure(amount: _money(monthTotal)),
              body:
                  '${l10n.settleHeroCount}: ${month.length} · '
                  '${l10n.settleHeroFree}: ${_money(monthFree)}',
            ),
          const SizedBox(height: Space.s12),
          Row(
            children: [
              Expanded(
                child: FincySearchField(
                  fieldKey: const ValueKey('settle-search'),
                  hint: l10n.settleSearchPayments,
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              IconButton(
                key: const ValueKey('settle-filter-date'),
                tooltip: l10n.settleDates,
                isSelected: _range != null,
                icon: const Icon(Icons.calendar_today_outlined),
                onPressed: _range == null
                    ? _pickDates
                    : () => setState(() => _range = null),
              ),
              IconButton(
                key: const ValueKey('settle-filter-category'),
                tooltip: l10n.settleFilter,
                isSelected: _category != null,
                icon: const Icon(Icons.filter_list_rounded),
                onPressed: () => _pickCategory(pool),
              ),
            ],
          ),
          Reveal(
            child: suggested.isEmpty
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: Space.s12),
                      FincyCard(
                        key: const ValueKey('settle-suggested'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(l10n.settleSuggested, style: soft),
                            for (final e in suggested)
                              _row(
                                l10n,
                                e,
                                subtitle: why(e),
                                keyPrefix: 'settle-suggest',
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          Reveal(
            child: shown.isNotEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: Space.s16),
                    child: Text(
                      narrowed ? l10n.settleNoMatch : l10n.settleNoPayments,
                      style: soft,
                    ),
                  ),
          ),
          for (final MapEntry(key: day, value: entries) in days.entries) ...[
            const SizedBox(height: Space.s12),
            FincyCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DayHeading(
                    day: day,
                    now: DateTime.utc(today.year, today.month, today.day),
                  ),
                  for (final e in entries) _row(l10n, e, subtitle: sub(e)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
