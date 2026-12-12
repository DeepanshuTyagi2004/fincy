import 'package:fincy_engine/fincy_engine.dart' show Direction, LedgerEntry;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart' show ledgerProvider, nowProvider;
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/section_header.dart';
import '../transaction/entry_display.dart';
import 'payment_suggestions.dart';
import 'splits_widgets.dart';

/// "Pick a payment" on the settle page (#187): the user's recent payments in
/// the right direction (those with the person's name first), a search over all
/// payments, and, once one is picked, that payment as a card. Nothing here
/// leaves the phone.
class SettlePaymentPicker extends ConsumerStatefulWidget {
  const SettlePaymentPicker({
    super.key,
    required this.receiving,
    required this.personName,
    required this.selected,
    required this.onPick,
  });

  /// The user is being paid: a received payment is picked; else a sent one.
  final bool receiving;
  final String personName;
  final LedgerEntry? selected;

  /// A payment was picked; null when the pick is cleared.
  final ValueChanged<LedgerEntry?> onPick;

  @override
  ConsumerState<SettlePaymentPicker> createState() =>
      _SettlePaymentPickerState();
}

class _SettlePaymentPickerState extends ConsumerState<SettlePaymentPicker> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Widget _row(AppLocalizations l10n, LedgerEntry e, {Widget? end}) {
    final colors = context.fincyColors;
    return OrbRow(
      key: ValueKey('settle-pay-${e.id}'),
      leading: Icon(
        e.direction == Direction.credit
            ? Icons.south_west_rounded
            : Icons.north_east_rounded,
        size: Sizes.tileIcon,
        color: colors.text,
      ),
      title: e.payeeLabelText(l10n),
      subtitle: formatIstDate(e.occurredAt),
      trailing: end ?? AmountText(e.paidAmount, paise: true),
      onTap: end == null ? () => widget.onPick(e) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final selected = widget.selected;
    final header = SectionHeader(title: l10n.settlePickTitle);
    if (selected != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: Space.s12),
          FincyCard(
            key: const ValueKey('settle-picked'),
            child: _row(
              l10n,
              selected,
              end: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: AmountText(selected.paidAmount, paise: true)),
                  IconButton(
                    key: const ValueKey('settle-unpick'),
                    tooltip: l10n.settleChangePayment,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => widget.onPick(null),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    final suggested = suggestPayments(
      ledger,
      receiving: widget.receiving,
      name: widget.personName,
      now: ref.watch(nowProvider),
    );
    final searching = _query.text.trim().isNotEmpty;
    final found = searchPayments(
      ledger,
      _query.text,
      receiving: widget.receiving,
    );
    final shown = searching ? found : suggested;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: Space.s12),
        TextField(
          key: const ValueKey('settle-search'),
          controller: _query,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: l10n.settleSearchPayments,
            prefixIcon: const Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: Space.s12),
        if (shown.isEmpty)
          Text(
            searching ? l10n.settleNoMatch : l10n.settleNoPayments,
            style: text.bodyMedium!.copyWith(color: colors.text3),
          )
        else ...[
          if (!searching) ...[
            Text(
              l10n.settleSuggested,
              style: text.bodySmall!.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s8),
          ],
          FincyCard(
            child: Column(
              children: separated([for (final e in shown) _row(l10n, e)]),
            ),
          ),
        ],
      ],
    );
  }
}
