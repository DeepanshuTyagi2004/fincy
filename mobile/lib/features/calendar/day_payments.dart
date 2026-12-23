import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../home/home_wave.dart';
import '../linked/linked_providers.dart';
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in entries)
          TransactionRow(
            entry: e,
            now: now,
            linkedCount: linked[e.groupId],
            swipeToSplit: false,
            underDay: true,
          ),
      ],
    );
  }
}
