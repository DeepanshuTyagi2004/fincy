import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/list_search.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../transaction/entry_display.dart';
import '../transaction/pattern_label.dart';
import '../transaction/txn_tile.dart';
import 'inbox_store.dart';
import '../../widgets/poster_text.dart';

/// The notifications inbox by day: payments and new patterns (budget, split
/// and security notices have no sender yet), newest first, unread ones marked
/// "New". Tapping one reads it.
class InboxPage extends ConsumerWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final items = ref.watch(inboxProvider);
    final notifier = ref.read(inboxProvider.notifier);
    final unread = ref.watch(inboxUnreadProvider);
    // The entry as it is now, not as it was when announced: it may have been
    // clubbed or recategorised since. The snapshot stays if it is gone.
    final current = {
      for (final e in ref.watch(ledgerProvider).value ?? const <LedgerEntry>[])
        e.id: e,
    };
    final ist = istNow(ref.watch(nowProvider));
    final midnight = istDayStartUtc(ist.year, ist.month, ist.day);
    bool isToday(InboxItem item) => !item.at.isBefore(midnight);
    final inset = FincyContentInset.of(context);

    Future<void> clear() async {
      final sure = await confirmDestructive(
        context,
        title: l10n.inboxClearTitle,
        goes: l10n.inboxClearGoes,
        stays: l10n.inboxClearStays,
        permanent: false,
        confirmLabel: l10n.inboxClear,
        cancelLabel: l10n.inboxClearCancel,
      );
      if (sure == true) notifier.clear();
    }

    Widget row(InboxItem item) {
      final entry = current[item.entry?.id] ?? item.entry;
      return _InboxRow(
        key: ValueKey('inbox-${item.id}'),
        item: item,
        entry: entry,
        onTap: () {
          notifier.markRead(item.id);
          final target = _target(item, entry);
          if (target != null) context.push(target);
        },
      );
    }

    List<Widget> section(String title, Iterable<InboxItem> rows) => [
      if (rows.isNotEmpty) ...[
        const SizedBox(height: Space.s16),
        SectionHeader(title: title),
        for (final item in rows) row(item),
      ],
    ];

    return FincyScaffold(
      // The header scrolls with the list, so rows never slide under a fixed
      // bar and get cut off.
      body: ListView(
        padding: EdgeInsets.only(bottom: inset + Space.s16),
        children: [
          FincyScreenHeader(
            title: l10n.inboxTitle,
            action: items.isEmpty
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (unread > 0)
                        FincyIconButton(
                          key: const ValueKey('inbox-read-all'),
                          icon: Icons.done_all_rounded,
                          label: l10n.inboxMarkAllRead,
                          onPressed: notifier.markAllRead,
                        ),
                      FincyIconButton(
                        key: const ValueKey('inbox-clear'),
                        icon: Icons.delete_outline_rounded,
                        label: l10n.inboxClear,
                        onPressed: clear,
                      ),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.screen),
            child: Morph(
              child: items.isEmpty
                  ? const _Empty(key: ValueKey('inbox-empty'))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Reveal(
                          child: unread > 0
                              ? Text(
                                  l10n.inboxNewCount(unread),
                                  style: FincyType.s.copyWith(
                                    color: colors.soft,
                                  ),
                                )
                              : null,
                        ),
                        ListSearch<InboxItem>(
                          items: items,
                          text: (item) {
                            final entry = current[item.entry?.id] ?? item.entry;
                            return [
                              _title(l10n, item, entry),
                              _body(l10n, item) ?? '',
                              formatIstDate(item.at),
                              formatIstTime(item.at),
                            ].join(' ');
                          },
                          builder: (context, shown) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ...section(
                                l10n.transactionsToday,
                                shown.where(isToday),
                              ),
                              ...section(
                                l10n.inboxEarlier,
                                shown.where((i) => !isToday(i)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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

/// Nothing here: what will arrive, and the way back.
class _Empty extends StatelessWidget {
  const _Empty({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    Widget arrives(IconData icon, String title, String when, String route) =>
        ListRow(
          leading: FincyAppTile.icon(icon, color: colors.text),
          title: title,
          subtitle: when,
          trailing: Icon(Icons.chevron_right_rounded, color: colors.soft),
          onTap: () => context.push(route),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s32),
        Semantics(
          header: true,
          child: PosterText(
            l10n.inboxEmptyTitle,
            style: FincyType.say48.copyWith(color: colors.text),
          ),
        ),
        const SizedBox(height: Space.s12),
        Text(
          l10n.inboxArrives,
          style: FincyType.body.copyWith(color: colors.soft),
        ),
        const SizedBox(height: Space.s24),
        arrives(
          Icons.payments_outlined,
          l10n.inboxArrivesPayments,
          l10n.inboxArrivesPaymentsWhen,
          Routes.transactions,
        ),
        arrives(
          Icons.auto_awesome_outlined,
          l10n.inboxArrivesPatterns,
          l10n.inboxArrivesPatternsWhen,
          Routes.insightsPatterns,
        ),
        const SizedBox(height: Space.s32),
        FincyButton(
          label: l10n.justPaidBackHome,
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.home),
        ),
      ],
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

/// A notice's heading, and the line under it.
String _title(AppLocalizations l10n, InboxItem item, LedgerEntry? entry) =>
    switch (item.kind) {
      InboxKind.payment => _paymentTitle(l10n, entry!),
      InboxKind.pattern => l10n.inboxPatternTitle(
        patternTitle(l10n, item.pattern!),
      ),
      _ => item.title!,
    };

String? _body(AppLocalizations l10n, InboxItem item) =>
    item.pattern == null ? item.body : l10n.inboxPatternBody;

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
    final title = _title(l10n, item, entry);
    final when = '${formatIstDate(item.at)}, ${formatIstTime(item.at)}';
    final body = _body(l10n, item);
    final icon = switch (item.kind) {
      // A payment shows its TxnTile instead of an icon.
      InboxKind.payment => Icons.payments_outlined,
      InboxKind.budget => Icons.pie_chart_outline_rounded,
      InboxKind.split => Icons.call_split_rounded,
      InboxKind.security => Icons.lock_outline,
      InboxKind.pattern => Icons.auto_awesome_outlined,
    };
    final footer = item.read ? when : '$when · ${l10n.inboxNew}';
    final hasBody = body != null && body.isNotEmpty;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: ListRow(
        leading: entry != null
            ? TxnTile(entry: entry)
            : FincyAppTile.icon(icon, color: colors.text),
        title: title,
        subtitle: hasBody ? body : null,
        // Its own line: the subtitle holds one, and would hide it.
        footer: Text(
          footer,
          style: Theme.of(
            context,
          ).textTheme.bodySmall!.copyWith(color: colors.soft),
        ),
        semanticsLabel: [
          if (!item.read) l10n.inboxUnread,
          title,
          if (hasBody) body,
          when,
        ].join('. '),
        onTap: onTap,
      ),
    );
  }
}
