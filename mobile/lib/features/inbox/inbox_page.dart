import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import 'inbox_store.dart';

/// The notifications inbox: payments, budget alerts, splits and security
/// notices, newest first, unread ones marked. Tapping one reads it.
class InboxPage extends ConsumerWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final items = ref.watch(inboxProvider);
    final notifier = ref.read(inboxProvider.notifier);
    final unread = ref.watch(inboxUnreadProvider);
    final inset = FincyContentInset.of(context);
    final colors = context.fincyColors;
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(
            title: l10n.inboxTitle,
            action: items.isEmpty
                ? null
                : PopupMenuButton<bool>(
                    key: const ValueKey('inbox-menu'),
                    icon: Icon(Icons.more_horiz_rounded, color: colors.text),
                    onSelected: (all) =>
                        all ? notifier.markAllRead() : notifier.clear(),
                    itemBuilder: (_) => [
                      if (unread > 0)
                        PopupMenuItem(
                          value: true,
                          child: Text(l10n.inboxMarkAllRead),
                        ),
                      PopupMenuItem(value: false, child: Text(l10n.inboxClear)),
                    ],
                  ),
          ),
          Expanded(
            child: items.isEmpty
                ? EmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: l10n.inboxEmptyTitle,
                    message: l10n.inboxEmptyMessage,
                  )
                : ListView.builder(
                    padding: EdgeInsets.only(
                      left: Space.screen,
                      right: Space.screen,
                      bottom: inset + Space.s16,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, i) => _InboxRow(
                      key: ValueKey('inbox-${items[i].id}'),
                      item: items[i],
                      onTap: () => notifier.markRead(items[i].id),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _InboxRow extends StatelessWidget {
  const _InboxRow({super.key, required this.item, required this.onTap});

  final InboxItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final amount = item.amount;
    final payee = item.payee ?? l10n.unknownPayee;
    final title = item.kind == InboxKind.payment
        ? (item.received
              ? l10n.inboxPaymentReceived(formatRupees(amount!), payee)
              : l10n.inboxPaymentSpent(formatRupees(amount!), payee))
        : item.title!;
    final when = '${formatIstDate(item.at)}, ${formatIstTime(item.at)}';
    final subtitle = item.body ?? when;
    final icon = switch (item.kind) {
      InboxKind.payment => Icons.north_east_rounded,
      InboxKind.budget => Icons.pie_chart_outline_rounded,
      InboxKind.split => Icons.call_split_rounded,
      InboxKind.security => Icons.lock_outline,
    };
    return ListRow(
      icon: icon,
      title: title,
      subtitle: subtitle,
      semanticsLabel: [
        if (!item.read) l10n.inboxUnread,
        title,
        subtitle,
      ].join('. '),
      trailing: item.read
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                color: colors.accent,
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: Sizes.badgeDot),
            ),
      onTap: onTap,
    );
  }
}
