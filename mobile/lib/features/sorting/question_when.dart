import '../../app/format.dart';
import '../../l10n/gen/app_localizations.dart';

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
