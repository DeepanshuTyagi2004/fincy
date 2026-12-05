import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/list_row.dart';
import '../transaction/entry_display.dart';

/// The transactions, newest first, built as they scroll into view. A tap opens
/// the detail, growing it out of the tapped row.
class RecentList extends StatelessWidget {
  const RecentList({super.key, required this.entries, required this.now});

  final List<LedgerEntry> entries;

  /// The current instant (UTC); a row from today shows its time, an older one
  /// its date.
  final DateTime now;

  @override
  Widget build(BuildContext context) => SliverList.builder(
    itemCount: entries.length,
    itemBuilder: (context, i) => _RecentRow(
      key: ValueKey('recent-${entries[i].id}'),
      entry: entries[i],
      now: now,
    ),
  );
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({super.key, required this.entry, required this.now});

  final LedgerEntry entry;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = formatIstDate(entry.occurredAt) == formatIstDate(now);
    final when = today
        ? formatIstTime(entry.occurredAt)
        : formatIstDate(entry.occurredAt);
    return ListRow(
      icon: entry.icon,
      title: entry.payeeName(l10n),
      subtitle: l10n.recentSubtitle(entry.methodLabel(l10n), when),
      trailing: AmountText(
        entry.amount,
        sign: entry.sign,
        size: AmountSize.medium,
      ),
      onTap: () {
        final box = context.findRenderObject()! as RenderBox;
        context.push(
          '/txn/${entry.id}',
          extra: box.localToGlobal(Offset.zero) & box.size,
        );
      },
    );
  }
}
