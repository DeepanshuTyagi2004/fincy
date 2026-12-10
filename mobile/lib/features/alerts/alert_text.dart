import 'package:fincy_engine/fincy_engine.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../platform/contract.g.dart';
import '../transaction/entry_display.dart';

/// The notification text for [show], the unhandled payments of today.
///
/// [newIds] are the payments to post now: only they get their own
/// notification, while every payment of [show] is a line of the group summary.
/// [masked] swaps each amount for [maskedAmount], as Home does. [now] (UTC)
/// picks the group's IST date and when the group clears itself.
AlertBatchMsg buildAlertBatch(
  AppLocalizations l10n,
  List<TodayPayment> show,
  Set<int> newIds, {
  required bool masked,
  required DateTime now,
}) {
  String amountOf(Paise amount) =>
      masked ? maskedAmount : formatRupees(amount, sign: AmountSign.spend);

  String titleOf(LedgerEntry e) =>
      '${amountOf(e.amount)} · ${e.payeeLabelText(l10n)}';

  final total = Paise(show.fold(0, (sum, p) => sum + p.entry.amount.value));
  final ist = istNow(now);
  final day = '${ist.year}-${_two(ist.month)}-${_two(ist.day)}';
  return AlertBatchMsg(
    alerts: [
      for (final p in show)
        if (newIds.contains(p.entry.id))
          PaymentAlertMsg(
            txnId: p.entry.id,
            title: titleOf(p.entry),
            body:
                '${p.sorted ? categoryLabel(l10n, p.category) : l10n.alertNotSorted}'
                ' · ${formatIstTime(p.entry.occurredAt)}',
            splitLabel: l10n.alertSplit,
            changeLabel: l10n.alertChangeCategory,
          ),
    ],
    groupKey: 'payments-$day',
    summaryTitle: l10n.alertSummaryTitle(
      show.length,
      masked ? maskedAmount : formatRupees(total),
    ),
    summaryLines: [for (final p in show) titleOf(p.entry)],
    publicText: l10n.alertPublicText,
    channelName: l10n.alertChannelName,
    clearAtMillis: nextIstMidnightUtc(now).millisecondsSinceEpoch,
  );
}

String _two(int n) => n.toString().padLeft(2, '0');
