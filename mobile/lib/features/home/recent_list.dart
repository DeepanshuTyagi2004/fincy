import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/ripple_tokens.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../transaction/transaction_row.dart';
import 'ripple_pulse.dart';

/// Home's latest transactions, newest first ("See all" opens the rest). A tap opens
/// the detail, growing it out of the tapped row. A row the money ripple
/// brings in is tinted for a moment, third in the ripple's order.
class RecentList extends StatelessWidget {
  const RecentList({
    super.key,
    required this.entries,
    required this.now,
    this.linked = const {},
  });

  /// How many of the newest transactions Home shows.
  static const count = 5;

  final List<LedgerEntry> entries;

  /// The current instant (UTC); a row from today shows its time, an older one
  /// its date.
  final DateTime now;

  /// Payments per clubbed group, by group id (`linkedCounts`).
  final Map<int, int> linked;

  @override
  Widget build(BuildContext context) => SliverList.builder(
    itemCount: entries.length,
    itemBuilder: (context, i) => RipplePulse(
      key: ValueKey('recent-${entries[i].id}'),
      step: RippleStep.recent,
      matches: (event) => event.ids.contains(entries[i].id),
      builder: (context, lit) => AnimatedContainer(
        duration: FincyDurations.m,
        decoration: BoxDecoration(
          color: context.fincyColors.accent.withValues(
            alpha: lit ? RippleTokens.rowTint : 0,
          ),
          borderRadius: BorderRadius.circular(Radii.small),
        ),
        child: TransactionRow(
          entry: entries[i],
          now: now,
          linkedCount: linked[entries[i].groupId],
        ),
      ),
    ),
  );
}
