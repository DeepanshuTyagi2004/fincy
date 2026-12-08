import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/list_row.dart';
import 'entry_display.dart';

/// One transaction as a list row. A tap opens the detail, growing it out of
/// the tapped row. [now] (UTC) decides whether the row shows a time (today)
/// or a date.
class TransactionRow extends StatelessWidget {
  const TransactionRow({super.key, required this.entry, required this.now});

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
      subtitle: l10n.recentSubtitle(
        entry.isTransfer ? entry.transferLabel(l10n) : entry.methodLabel(l10n),
        when,
      ),
      trailing: AmountText(
        entry.amount,
        sign: entry.sign,
        size: AmountSize.medium,
      ),
      onTap: () {
        final box = context.findRenderObject()! as RenderBox;
        context.push(
          Routes.txn(entry.id),
          extra: box.localToGlobal(Offset.zero) & box.size,
        );
      },
    );
  }
}
