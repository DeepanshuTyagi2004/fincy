import 'package:fincy_engine/fincy_engine.dart' show LedgerEntry, manualBank;

import '../../app/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../transaction/entry_display.dart';

/// When a payment was made, for a Just paid card: "Today, 1:12 pm",
/// "Yesterday, 9:05 am", else "8 Dec 2026, 9:42 pm" (IST days).
String questionWhen(AppLocalizations l10n, DateTime at, DateTime now) {
  final day = istNow(at);
  final today = istNow(now);
  final gap = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  final label = switch (gap) {
    0 => l10n.transactionsToday,
    1 => l10n.justPaidYesterday,
    _ => formatIstDate(at),
  };
  return l10n.txnWhenValue(label, formatIstTime(at));
}

/// The line under a payee: bank, method, [when] and, for several payments, how
/// many. A payment added by hand has no bank ([manualBank] is a placeholder).
String paymentSubLine(
  AppLocalizations l10n,
  LedgerEntry e,
  String when, {
  int count = 1,
}) {
  final method = e.methodLabel(l10n);
  if (e.bank == manualBank) {
    return count > 1
        ? l10n.justPaidSubLineNoBankMany(method, when, count)
        : l10n.justPaidSubLineNoBank(method, when);
  }
  return count > 1
      ? l10n.justPaidSubLineMany(e.bank, method, when, count)
      : l10n.justPaidSubLine(e.bank, method, when);
}
