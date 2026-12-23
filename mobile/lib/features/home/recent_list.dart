import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/ripple_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/section_header.dart';
import '../transaction/transaction_row.dart';
import 'ripple_pulse.dart';

/// Home's newest payments as plain lists, one per IST day: whole days, newest
/// first, until at least [count] rows show. Each day is headed by its spend.
class RecentList extends StatelessWidget {
  const RecentList({
    super.key,
    required this.entries,
    required this.now,
    this.daySpend = const {},
    this.linked = const {},
    this.onReview,
  });

  static const count = 5;

  /// Newest first, clubbed members left out.
  final List<LedgerEntry> entries;
  final DateTime now;

  /// Spend by IST day (`istDay`), as the month's daily totals count it.
  final Map<DateTime, Paise> daySpend;

  /// Payments per clubbed group, by group id (`linkedCounts`).
  final Map<int, int> linked;

  /// Opens today's payments to check them; null when none wait.
  final VoidCallback? onReview;

  static DateTime istDay(DateTime utc) {
    final ist = istNow(utc);
    return DateTime.utc(ist.year, ist.month, ist.day);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final today = istDay(now);
    final masked = AmountMask.of(context);
    final days = <DateTime, List<LedgerEntry>>{};
    var held = 0;
    for (final e in entries) {
      final day = istDay(e.occurredAt);
      if (held >= count && !days.containsKey(day)) break;
      (days[day] ??= []).add(e);
      held++;
    }
    String title(DateTime day) => switch (today.difference(day).inDays) {
      0 => l10n.transactionsToday,
      1 => l10n.justPaidYesterday,
      _ => '${day.day} ${monthShort(day.month, locale)}',
    };
    return SliverList.list(
      children: [
        for (final MapEntry(key: day, value: rows) in days.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: Space.s24),
            child: SectionHeader(
              title: title(day),
              total: switch (daySpend[day]) {
                null => null,
                _ when masked => maskedAmount,
                final spent => formatRupees(spent),
              },
              actionLabel: day == today && onReview != null
                  ? l10n.todayReview
                  : null,
              onAction: day == today ? onReview : null,
            ),
          ),
          for (final e in rows)
            RipplePulse(
              key: ValueKey('recent-${e.id}'),
              step: RippleStep.recent,
              matches: (event) => event.ids.contains(e.id),
              builder: (context, lit) => AnimatedContainer(
                duration: FincyDurations.m,
                decoration: BoxDecoration(
                  color: colors.text.withValues(
                    alpha: lit ? RippleTokens.rowTint : 0,
                  ),
                  borderRadius: BorderRadius.circular(Radii.small),
                ),
                child: TransactionRow(
                  entry: e,
                  now: now,
                  linkedCount: linked[e.groupId],
                ),
              ),
            ),
        ],
      ],
    );
  }
}
