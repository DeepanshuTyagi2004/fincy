import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/auth/entitlement.dart';
import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/providers.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_search.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/list_row.dart';
import '../../widgets/states.dart';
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
      return const SizedBox(
        height: Sizes.emptyCardHeight,
        child: ReadingState(),
      );
    }
    return ref
        .watch(recurringProvider)
        .whenKept(
          loading: () => SizedBox(
            height: Sizes.emptyCardHeight,
            child: LoadingState(message: l10n.recurringLoading),
          ),
          error: (_, _) => SizedBox(
            height: FrameTokens.posterRoom,
            child: ErrorState(
              title: l10n.recurringErrorTitle,
              message: l10n.recurringErrorMessage,
              actionLabel: l10n.homeErrorRetry,
              onAction: () => ref.invalidate(recurringProvider),
            ),
          ),
          data: (items) => items.isEmpty
              ? const _RecurringEmpty()
              : _RecurringData(items: items),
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
      ),
    );
  }
}

/// What the row calls the payee: the merchant directory's name, else the
/// payee as the ledger names it, as Top spends and the list do.
String _nameOf(RecurringPayment r) => r.merchantName ?? r.name;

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
    final now = istNow(ref.watch(nowProvider));
    final today = DateTime.utc(now.year, now.month, now.day);
    String due(DateTime next) {
      final at = istNow(next);
      final date = formatIstDate(next);
      final days = DateTime.utc(
        at.year,
        at.month,
        at.day,
      ).difference(today).inDays;
      // "Next" only while the day is still to come.
      return days < 0
          ? l10n.recurringExpected(date)
          : '${l10n.recurringNext(date)} · ${l10n.recurringInDays(days)}';
    }

    final soft = FincyType.body.copyWith(color: colors.soft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.recurringEveryMonth, style: soft),
        const SizedBox(height: Space.s8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: AmountText(
            total,
            sign: AmountSign.spend,
            size: AmountSize.hero,
          ),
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
                            child: TxnTile(entry: _tileEntry(r)),
                          ),
                          title: _nameOf(r),
                          trailing: AmountText(
                            r.amount,
                            sign: AmountSign.spend,
                          ),
                          // Opens exactly this payee's payments, the group Top
                          // spends opens.
                          onTap: () => context.push(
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
            ],
          ),
        ),
      ],
    );
  }
}
