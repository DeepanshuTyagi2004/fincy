import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/list_search.dart';
import '../home/home_wave.dart';
import '../linked/linked_providers.dart';
import '../transaction/entry_display.dart';
import '../transaction/transaction_row.dart';

/// The payments of one IST day, newest first, a clubbed group as one row.
/// [received] picks one side, the one a total counts: money in, or spending
/// without transfers. Null lists everything.
List<LedgerEntry> dayEntries(
  List<LedgerEntry> ledger,
  YearMonth month,
  int day, {
  bool? received,
}) {
  final from = istDayStartUtc(month.year, month.month, day);
  final to = istDayStartUtc(month.year, month.month, day + 1);
  return [
    for (final e
        in received == null
            ? withoutClubbedMembers(ledger)
            : wavePayments(ledger, month, received: received))
      if (!e.occurredAt.isBefore(from) && e.occurredAt.isBefore(to)) e,
  ];
}

/// What a search over a payment's row matches: who, what, when, the note and,
/// unless amounts are hidden, the amounts.
String paymentSearchText(
  AppLocalizations l10n,
  LedgerEntry e, {
  required bool masked,
  int? linkedCount,
}) => [
  e.payeeLabelText(l10n),
  e.typeLabel(l10n, linkedCount: linkedCount),
  formatIstTime(e.occurredAt),
  ?e.note,
  if (!masked) ...[formatRupees(e.amount), formatRupees(e.paidAmount)],
].join(' ');

/// A day's rows, or the words for a day without any: the body of the calendar's
/// day card and of the day sheet.
class DayPayments extends ConsumerWidget {
  const DayPayments({
    super.key,
    required this.month,
    required this.day,
    this.received,
  });

  final YearMonth month;
  final int day;
  final bool? received;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    final linked = linkedCounts(ledger);
    final entries = dayEntries(ledger, month, day, received: received);
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s16),
        child: Text(
          istDayStartUtc(month.year, month.month, day).isAfter(now)
              ? l10n.calendarDayFuture
              : received ?? false
              ? l10n.calendarNoReceived
              : l10n.calendarNoSpending,
          style: FincyType.p.copyWith(color: context.fincyColors.soft),
        ),
      );
    }
    final masked = AmountMask.of(context);
    return ListSearch<LedgerEntry>(
      // Another day starts with an empty search.
      key: ValueKey((month, day, received)),
      items: entries,
      text: (e) => paymentSearchText(
        l10n,
        e,
        masked: masked,
        linkedCount: linked[e.groupId],
      ),
      builder: (context, shown) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final e in shown)
            TransactionRow(
              key: ValueKey('day-${e.id}'),
              entry: e,
              now: now,
              linkedCount: linked[e.groupId],
              swipeToSplit: false,
              underDay: true,
            ),
        ],
      ),
    );
  }
}
