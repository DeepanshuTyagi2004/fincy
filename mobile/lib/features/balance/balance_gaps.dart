import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../l10n/gen/app_localizations.dart';

/// The newest balance gap still open (#201; money that moved between two
/// balance messages with no row to show for it), as of the last settled
/// moment (#115): it waits for the read to settle and is read again when the
/// settled ledger changes, so a payment added by hand closes its gap at once.
/// No automatic retry, like [ledgerProvider].
final balanceGapsProvider = FutureProvider<List<BalanceGap>>((ref) async {
  ref.watch(ledgerProvider);
  final engine = ref.watch(engineProvider);
  final now = ref.watch(nowProvider);
  await untilSettled(ref);
  return engine.balanceGaps(now: now);
}, retry: (_, _) => null);

/// "₹480 more in Canara ••1234 than Fincy saw. Money received?", or the
/// "less ... Money spent?" form for money that left. [masked] prints
/// [maskedAmount] for the amount (Home's "Hide amounts").
String balanceGapMessage(
  AppLocalizations l10n,
  BalanceGap gap, {
  bool masked = false,
}) {
  final amount = masked ? maskedAmount : formatRupees(gap.amount);
  return gap.direction == Direction.credit
      ? l10n.balanceGapReceived(amount, gap.bank, gap.accountLast4)
      : l10n.balanceGapSpent(amount, gap.bank, gap.accountLast4);
}

/// "Between 12 Dec, 3:10 pm and 13 Dec, 9:02 am", in IST. A date outside the
/// IST year of [now] shows its year.
String balanceGapWindow(BuildContext context, BalanceGap gap, DateTime now) {
  final locale = Localizations.localeOf(context).languageCode;
  final year = istNow(now).year;
  String at(DateTime utc) {
    final ist = istNow(utc);
    final day = ist.year == year
        ? '${ist.day} ${monthShort(ist.month, locale)}'
        : formatIstDate(utc);
    return '$day, ${formatIstTime(utc)}';
  }

  return AppLocalizations.of(
    context,
  ).balanceGapWindow(at(gap.from), at(gap.to));
}

/// Opens Add on the gap: its direction, amount, the time of the later
/// message, and the account, so saving it closes the gap.
void addBalanceGap(BuildContext context, BalanceGap gap) => context.push(
  Routes.addPrefilled(
    direction: gap.direction,
    amount: gap.amount,
    at: gap.to,
    bank: gap.bank,
    accountLast4: gap.accountLast4,
  ),
);

/// Hides [gap] for good and reads the open gaps again.
Future<void> dismissBalanceGap(WidgetRef ref, BalanceGap gap) async {
  await ref.read(engineProvider).dismissBalanceGap(gap);
  ref.invalidate(balanceGapsProvider);
}
