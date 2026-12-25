import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/providers.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_search.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/morph.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/list_row.dart';
import '../../widgets/states.dart';
import '../transaction/transaction_row.dart';
import '../transaction/txn_tile.dart';
import 'premium_previews.dart';
import 'trends_data.dart';

/// Recurring payments (Premium, decision #66): what Fincy found that repeats
/// every month, what it adds up to and what renews next. From the on-phone
/// engine; a Free user sees a locked card that opens the paywall.
class RecurringPage extends ConsumerWidget {
  const RecurringPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final premium = ref.watch(entitlementProvider).premium;
    return FincyScaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: FincyContentInset.of(context) + Space.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FincyScreenHeader(title: l10n.recurringTitle),
            Padding(
              padding: const EdgeInsets.all(Space.screen),
              child: premium
                  ? const _RecurringBody()
                  : LockedCard(
                      title: l10n.recurringLockedTitle,
                      benefit: l10n.recurringLockedBenefit,
                      onUnlock: () => context.push(Routes.paywall),
                      preview: const RecurringLockPreview(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecurringBody extends ConsumerWidget {
  const _RecurringBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Recurring amounts and totals need classified rows (#95).
    if (ref.watch(firstReadProvider)) {
      return const Morph(
        child: SizedBox(
          key: ValueKey('reading'),
          height: Sizes.emptyCardHeight,
          child: ReadingState(),
        ),
      );
    }
    return Morph(
      child: ref
          .watch(recurringProvider)
          .whenKept(
            loading: () => KeyedSubtree(
              key: const ValueKey('loading'),
              child: SizedBox(
                height: Sizes.emptyCardHeight,
                child: LoadingState(message: l10n.recurringLoading),
              ),
            ),
            error: (_, _) => KeyedSubtree(
              key: const ValueKey('error'),
              child: SizedBox(
                height: FrameTokens.posterRoom,
                child: ErrorState(
                  title: l10n.recurringErrorTitle,
                  message: l10n.recurringErrorMessage,
                  actionLabel: l10n.homeErrorRetry,
                  onAction: () => ref.invalidate(recurringProvider),
                ),
              ),
            ),
            data: (items) => KeyedSubtree(
              key: ValueKey(items.isEmpty),
              child: items.isEmpty
                  ? const _RecurringEmpty()
                  : _RecurringData(items: items),
            ),
          ),
    );
  }
}

/// Nothing found yet.
class _RecurringEmpty extends StatelessWidget {
  const _RecurringEmpty();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: FrameTokens.posterRoom,
      child: EmptyState(
        icon: Icons.autorenew_rounded,
        title: l10n.recurringEmptyTitle,
        message: l10n.recurringEmptyMessage,
        flush: true,
      ),
    );
  }
}

/// What the row calls the payee: the merchant directory's name, else the
/// payee as the ledger names it, as Top spends and the list do.
String _nameOf(RecurringPayment r) => r.merchantName ?? r.name;

/// The newest ledger payment of [r], when the ledger has it.
LedgerEntry? _latestOf(List<LedgerEntry> ledger, RecurringPayment r) {
  if (r.txnIds.isEmpty) return null;
  final id = r.txnIds.last;
  for (final e in ledger) {
    if (e.id == id) return e;
  }
  return null;
}

/// When [next] is due, against today in IST.
String _due(AppLocalizations l10n, DateTime next, DateTime now) {
  final today = istNow(now);
  final at = istNow(next);
  final date = formatIstDate(next);
  final days = DateTime.utc(
    at.year,
    at.month,
    at.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  // "Next" only while the day is still to come.
  return days < 0
      ? l10n.recurringExpected(date)
      : '${l10n.recurringNext(date)} · ${l10n.recurringInDays(days)}';
}

/// A recurring payment as the ledger entry its tile draws: the same brand
/// colour, logo slot and initial as a transaction row (#101).
LedgerEntry _tileEntry(RecurringPayment r) => LedgerEntry(
  id: 0,
  amount: r.amount,
  direction: Direction.debit,
  ledgerClass: LedgerClass.spend,
  occurredAt: r.lastSeen,
  bank: '',
  method: PaymentMethod.other,
  counterparty: r.name,
  category: 'subscriptions',
  merchantName: r.merchantName,
  merchantId: r.merchantId,
  merchantColor: r.merchantColor,
);

class _RecurringData extends ConsumerWidget {
  const _RecurringData({required this.items});

  final List<RecurringPayment> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final total = items.fold(const Paise(0), (sum, r) => sum + r.amount);
    final now = ref.watch(nowProvider);
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    String due(DateTime next) => _due(l10n, next, now);

    final soft = FincyType.body.copyWith(color: colors.soft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.recurringEveryMonth, style: soft),
        const SizedBox(height: Space.s8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: AmountText(total, size: AmountSize.hero),
        ),
        const SizedBox(height: Space.s8),
        Text(l10n.recurringFound(items.length), style: soft),
        const SizedBox(height: Space.s16),
        // Soonest first: each date over its payment.
        ListSearch<RecurringPayment>(
          items: items,
          text: (r) =>
              '${_nameOf(r)} ${due(r.nextExpected)} ${formatRupees(r.amount)}',
          builder: (context, shown) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final r in shown)
                // The real payment gives the tile and the category line.
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: colors.line)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(top: Space.s12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          due(r.nextExpected),
                          style: FincyType.s.copyWith(color: colors.soft),
                        ),
                        ListRow(
                          key: ValueKey('recurring-${r.key}'),
                          leading: ExcludeSemantics(
                            child: TxnTile(
                              entry: _latestOf(ledger, r) ?? _tileEntry(r),
                            ),
                          ),
                          title: _nameOf(r),
                          subtitle: switch (_latestOf(ledger, r)) {
                            final e? => categoryLabel(l10n, e.category),
                            null => null,
                          },
                          trailing: AmountText(r.amount),
                          onTap: () =>
                              context.push(Routes.recurringItem(r.key)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One recurring payment: how often, how much, when next, and each past
/// payment, which opens its details.
class RecurringItemPage extends ConsumerWidget {
  const RecurringItemPage({super.key, required this.itemKey});

  final String itemKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(entitlementProvider).premium) return const RecurringPage();
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final items = ref.watch(recurringProvider);
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    final now = ref.watch(nowProvider);
    final r = [
      for (final item in items.value ?? const <RecurringPayment>[])
        if (item.key == itemKey) item,
    ].firstOrNull;
    final soft = FincyType.body.copyWith(color: colors.soft);
    final latest = r == null ? null : _latestOf(ledger, r);
    final ids = {...?r?.txnIds};
    // Newest first, as the ledger lists them.
    final past = [
      for (final e in ledger)
        if (ids.contains(e.id)) e,
    ];
    return FincyScaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: FincyContentInset.of(context) + Space.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FincyScreenHeader(
              title: r == null ? l10n.recurringTitle : _nameOf(r),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.screen),
              child: Morph(
                child: KeyedSubtree(
                  key: ValueKey(r == null),
                  child: r == null
                      // Still loading, failed or no longer recurring: the list
                      // page's own states say which.
                      ? const _RecurringBody()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ListRow(
                              leading: ExcludeSemantics(
                                child: TxnTile(entry: latest ?? _tileEntry(r)),
                              ),
                              title: l10n.recurringEveryMonth,
                              subtitle: latest == null
                                  ? null
                                  : categoryLabel(l10n, latest.category),
                            ),
                            const SizedBox(height: Space.s8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: AmountText(
                                r.amount,
                                size: AmountSize.hero,
                              ),
                            ),
                            const SizedBox(height: Space.s8),
                            Text(_due(l10n, r.nextExpected, now), style: soft),
                            const SizedBox(height: Space.s24),
                            for (final e in past)
                              TransactionRow(
                                entry: e,
                                now: now,
                                swipeToSplit: false,
                              ),
                            const SizedBox(height: Space.s16),
                            FincyButton(
                              label: l10n.saveSeePayments,
                              kind: FincyButtonKind.secondary,
                              // Exactly this payee's payments, the group Top
                              // spends opens.
                              onPressed: () => context.push(
                                Routes.transactionsFiltered(
                                  merchantId: r.merchantId,
                                  payee: r.name,
                                  spentOnly: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
