import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txinbox_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/rings.dart';
import '../../widgets/satellite.dart';
import '../../widgets/screen_header.dart';
import '../transaction/entry_display.dart';
import '../transaction/pattern_label.dart';
import '../transaction/txn_tile.dart';
import 'inbox_store.dart';

/// The notifications inbox: payments and new patterns (budget, split and
/// security notices have no sender yet), newest first, unread ones marked. Tapping one reads it.
class InboxPage extends ConsumerWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final items = ref.watch(inboxProvider);
    final notifier = ref.read(inboxProvider.notifier);
    final unread = ref.watch(inboxUnreadProvider);
    // The entry as it is now, not as it was when announced: it may have been
    // clubbed or recategorised since. The snapshot stays if it is gone.
    final current = {
      for (final e in ref.watch(ledgerProvider).value ?? const <LedgerEntry>[])
        e.id: e,
    };
    LedgerEntry? entryOf(InboxItem item) =>
        current[item.entry?.id] ?? item.entry;
    final inset = FincyContentInset.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final header = FincyScreenHeader(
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
    );
    // The header scrolls with the list (prototype), so rows never slide
    // under a fixed bar and get cut off.
    return FincyScaffold(
      body: ListView(
        padding: EdgeInsets.only(bottom: inset + Space.s16),
        children: [
          header,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.screen),
            child: items.isEmpty
                // Nothing to read: the hero with the message right under
                // it, no second bell and no "0 new" chip.
                ? Column(
                    key: const ValueKey('inbox-empty'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Hero(unread: 0, total: 0),
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.inboxEmptyTitle,
                          textAlign: TextAlign.center,
                          style: text.titleLarge,
                        ),
                      ),
                      const SizedBox(height: Space.s8),
                      Text(
                        l10n.inboxEmptyMessage,
                        textAlign: TextAlign.center,
                        style: text.bodyMedium!.copyWith(color: colors.text2),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Hero(unread: unread, total: items.length),
                      FincyCard(
                        padding: EdgeInsets.zero,
                        child: Material(
                          type: MaterialType.transparency,
                          child: Column(
                            children: [
                              for (var i = 0; i < items.length; i++) ...[
                                if (i > 0)
                                  Divider(height: 1, color: colors.line),
                                _InboxRow(
                                  key: ValueKey('inbox-${items[i].id}'),
                                  item: items[i],
                                  entry: entryOf(items[i]),
                                  onTap: () {
                                    notifier.markRead(items[i].id);
                                    final target = _target(
                                      items[i],
                                      entryOf(items[i]),
                                    );
                                    if (target != null) context.push(target);
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Where a tap goes: a payment opens its transaction (a clubbed one its
/// group, as in every list), a pattern the patterns page; the other kinds
/// only get read.
String? _target(InboxItem item, LedgerEntry? entry) => switch (item.kind) {
  InboxKind.payment =>
    entry!.txnKind == TxnKind.linked && entry.groupId != null
        ? Routes.linkedGroupOf(entry.groupId!)
        : Routes.txn(entry.id),
  InboxKind.pattern => Routes.insightsPatterns,
  _ => null,
};

/// The bell inside turning rings, with how many are new and how many in all
/// (prototype `#ntHero`).
class _Hero extends StatelessWidget {
  const _Hero({required this.unread, required this.total});

  final int unread;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s16),
      child: Center(
        child: Rings(
          size: TxInboxTokens.inboxRings,
          ringCount: 2,
          center: FincyCard(
            radius: Radii.pill,
            child: SizedBox.square(
              dimension: TxInboxTokens.inboxBell,
              child: Icon(
                Icons.notifications_none_rounded,
                color: colors.text,
                size: Sizes.tileIcon,
              ),
            ),
          ),
          satellites: [
            if (total > 0)
              RingSatellite(
                angle: TxInboxTokens.newAngle,
                ring: 2,
                child: Satellite(label: l10n.inboxNewCount(unread)),
              ),
            if (total > 0)
              RingSatellite(
                angle: TxInboxTokens.totalAngle,
                ring: 2,
                child: Satellite(label: l10n.inboxTotalCount(total)),
              ),
          ],
        ),
      ),
    );
  }
}

/// What the payment is now: money moved between own accounts, a card bill, a
/// linked group or a row to check was not "spent".
String _paymentTitle(AppLocalizations l10n, LedgerEntry entry) {
  final amount = formatRupees(entry.amount);
  final payee = payeeLabelString(entry.payeeLabel, l10n);
  return switch (entry.txnKind) {
    TxnKind.spend => l10n.inboxPaymentSpent(amount, payee),
    TxnKind.received => l10n.inboxPaymentReceived(amount, payee),
    TxnKind.selfTransfer => l10n.inboxPaymentMoved(amount, payee),
    TxnKind.cardBill => l10n.inboxPaymentCardBill(amount, payee),
    TxnKind.linked => l10n.inboxPaymentLinked(amount, payee),
    TxnKind.check when entry.excluded => l10n.inboxPaymentNot(amount, payee),
    TxnKind.check => l10n.inboxPaymentCheck(amount, payee),
  };
}

class _InboxRow extends StatelessWidget {
  const _InboxRow({
    super.key,
    required this.item,
    required this.entry,
    required this.onTap,
  });

  final InboxItem item;

  /// The payment as it is now (see [InboxPage]); null for other kinds.
  final LedgerEntry? entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final entry = this.entry;
    final pattern = item.pattern;
    final title = switch (item.kind) {
      InboxKind.payment => _paymentTitle(l10n, entry!),
      InboxKind.pattern => l10n.inboxPatternTitle(patternTitle(l10n, pattern!)),
      _ => item.title!,
    };
    final when = '${formatIstDate(item.at)}, ${formatIstTime(item.at)}';
    final body = pattern == null ? item.body : l10n.inboxPatternBody;
    final icon = switch (item.kind) {
      // A payment shows its TxnTile instead of an icon.
      InboxKind.payment => null,
      InboxKind.budget => Icons.pie_chart_outline_rounded,
      InboxKind.split => Icons.call_split_rounded,
      InboxKind.security => Icons.lock_outline,
      InboxKind.pattern => Icons.auto_awesome_outlined,
    };
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: [
        if (!item.read) l10n.inboxUnread,
        title,
        if (body != null && body.isNotEmpty) body,
        when,
      ].join('. '),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: LitTokens.padX,
              vertical: Space.s12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: TxInboxTokens.dotColumn,
                  height: TxInboxTokens.iconColumn,
                  child: item.read
                      ? null
                      : Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.accent,
                              shape: BoxShape.circle,
                            ),
                            child: const SizedBox.square(
                              dimension: Sizes.badgeDot,
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: Space.s12),
                if (entry != null)
                  TxnTile(entry: entry)
                else
                  SizedBox.square(
                    dimension: TxInboxTokens.iconColumn,
                    child: Icon(
                      icon,
                      color: colors.text,
                      size: TxInboxTokens.iconColumn,
                    ),
                  ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleMedium),
                      if (body != null && body.isNotEmpty) ...[
                        const SizedBox(height: Space.s4),
                        Text(
                          body,
                          style: text.bodyMedium!.copyWith(color: colors.text2),
                        ),
                      ],
                      const SizedBox(height: Space.s4),
                      Text(
                        when,
                        style: text.bodySmall!.copyWith(color: colors.text3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
