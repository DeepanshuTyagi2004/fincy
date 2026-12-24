import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/async_keep.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/morph.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/list_search.dart';
import '../../widgets/states.dart';
import '../linked/open_payment_body.dart';
import 'entry_display.dart';
import 'txn_tile.dart';

/// The payments that can be the same payment as this one, nearest first. Read
/// again whenever the ledger changes, and dropped with the sheet: nothing of
/// one account's payees is left for the next.
final samePaymentCandidatesProvider = FutureProvider.autoDispose
    .family<List<LedgerEntry>, int>((ref, txnId) {
      ref.watch(ledgerProvider);
      return ref.watch(engineProvider).samePaymentCandidates(txnId);
    }, retry: (_, _) => null);

/// Asks which payment is the same as [txnId]: its id, or null when dismissed.
Future<int?> showSamePaymentSheet(BuildContext context, int txnId) =>
    showFincyBottomSheet<int>(
      context,
      title: AppLocalizations.of(context).samePaymentTitle,
      builder: (_) => _SamePayments(txnId: txnId),
    );

class _SamePayments extends ConsumerWidget {
  const _SamePayments({required this.txnId});

  final int txnId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref
        .watch(samePaymentCandidatesProvider(txnId))
        .whenKept(
          loading: () => LoadingState(message: l10n.homeLoading),
          error: (_, _) => ErrorState(
            title: l10n.homeErrorTitle,
            message: l10n.homeErrorMessage,
            actionLabel: l10n.homeErrorRetry,
            onAction: () =>
                ref.invalidate(samePaymentCandidatesProvider(txnId)),
          ),
          data: (list) => list.isEmpty
              ? Text(
                  l10n.samePaymentNone,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: context.fincyColors.text2,
                  ),
                )
              : ListSearch<LedgerEntry>(
                  items: list,
                  text: (e) => [
                    e.payeeLabelText(l10n),
                    formatIstDate(e.occurredAt),
                    formatIstTime(e.occurredAt),
                    e.shortSourceLabel(l10n),
                    formatRupees(e.amount),
                  ].join(' '),
                  builder: (context, shown) => Column(
                    children: [for (final e in shown) _Candidate(entry: e)],
                  ),
                ),
        );
    // Loading, then the list: one fades into the other.
    return Morph(
      child: KeyedSubtree(key: ValueKey(state.runtimeType), child: state),
    );
  }
}

/// One payment: a tap on it opens it (#130), the button picks it.
class _Candidate extends StatelessWidget {
  const _Candidate({required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final payee = entry.payeeLabelText(l10n);
    final when = l10n.txnWhenValue(
      formatIstDate(entry.occurredAt),
      formatIstTime(entry.occurredAt),
    );
    final source = entry.shortSourceLabel(l10n);
    final amount = formatRupees(entry.amount);
    final detail = text.bodySmall!.copyWith(color: colors.text2);
    return Row(
      children: [
        Expanded(
          child: OpenPaymentBody(
            id: entry.id,
            label: [payee, when, source, amount].join(', '),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s8),
              child: Row(
                spacing: Space.s12,
                children: [
                  TxnTile(entry: entry),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          payee,
                          maxLines: Sizes.payeeMaxLines,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium,
                        ),
                        Text(when, style: detail),
                        Text(source, style: detail),
                        AmountText(
                          entry.amount,
                          size: AmountSize.small,
                          sign: entry.sign,
                          alignment: AlignmentDirectional.centerStart,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        FincyIconButton(
          key: ValueKey('same-pick-${entry.id}'),
          icon: Icons.add_link_rounded,
          label: l10n.samePaymentPick,
          onPressed: () => Navigator.of(context).pop(entry.id),
        ),
      ],
    );
  }
}
