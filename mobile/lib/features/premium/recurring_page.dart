import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/auth/entitlement.dart';
import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/providers.dart';
import '../../app/theme/premium_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/rings.dart';
import '../../widgets/satellite.dart';
import '../../widgets/states.dart';
import '../transaction/txn_tile.dart';
import 'premium_header.dart';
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
    // The header scrolls with the content (prototype), so the rings and
    // their chips never slide under a fixed bar and get cut off.
    return FincyScaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: Space.screen,
          right: Space.screen,
          bottom: FincyContentInset.of(context) + Space.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PremiumHeader(
              title: l10n.recurringTitle,
              padding: PremiumHeader.scrollPadding,
            ),
            const SizedBox(height: Space.s16),
            if (premium)
              const _RecurringBody()
            else
              LockedCard(
                title: l10n.recurringLockedTitle,
                benefit: l10n.recurringLockedBenefit,
                onUnlock: () => context.push(Routes.paywall),
                preview: const RecurringLockPreview(),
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
            height: Sizes.emptyCardHeight + Space.s48,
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

/// Nothing found yet: the same rings hero as the list, with the lone icon and
/// the explanation under it, so the screen keeps its shape.
class _RecurringEmpty extends StatelessWidget {
  const _RecurringEmpty();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return Entrance(
      index: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Rings(
              size: PremiumTokens.recurringRings,
              center: ExcludeSemantics(
                child: Icon(
                  Icons.autorenew_rounded,
                  size: Sizes.heroTileIcon,
                  color: colors.accent,
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.s24),
          Semantics(
            header: true,
            child: Text(
              l10n.recurringEmptyTitle,
              textAlign: TextAlign.center,
              style: text.titleLarge,
            ),
          ),
          const SizedBox(height: Space.s8),
          Text(
            l10n.recurringEmptyMessage,
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(color: colors.text2),
          ),
        ],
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
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final total = items.fold(const Paise(0), (sum, r) => sum + r.amount);
    final now = istNow(ref.watch(nowProvider));
    final today = DateTime.utc(now.year, now.month, now.day);
    String due(DateTime next) {
      final at = istNow(next);
      final date = formatIstDate(next);
      // "Next" only while the day is still to come.
      return DateTime.utc(at.year, at.month, at.day).isBefore(today)
          ? l10n.recurringExpected(date)
          : l10n.recurringNext(date);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Entrance(
          index: 0,
          child: Center(
            child: Rings(
              size: PremiumTokens.recurringRings,
              satellites: [
                for (final (i, r)
                    in items.take(PremiumTokens.maxSatellites).indexed)
                  RingSatellite(
                    angle: i * 360 / PremiumTokens.maxSatellites,
                    ring: PremiumTokens.satelliteRing,
                    child: Satellite(
                      leading: const Icon(
                        Icons.autorenew_rounded,
                        size: Sizes.pillIcon,
                      ),
                      label: _nameOf(r).split(' ').first,
                    ),
                  ),
              ],
              center: Padding(
                padding: const EdgeInsets.all(Space.s16),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.recurringEveryMonth,
                        textAlign: TextAlign.center,
                        style: text.bodySmall!.copyWith(color: colors.text2),
                      ),
                      AmountText(
                        total,
                        sign: AmountSign.spend,
                        size: AmountSize.large,
                        alignment: Alignment.center,
                      ),
                      Text(
                        l10n.recurringFound(items.length),
                        textAlign: TextAlign.center,
                        style: text.bodySmall!.copyWith(color: colors.text2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.s16),
        Entrance(
          index: 1,
          child: FincyCard(
            padding: const EdgeInsets.symmetric(horizontal: LitTokens.padX),
            child: Column(
              children: [
                for (final r in items)
                  ListRow(
                    key: ValueKey('recurring-${r.key}'),
                    leading: ExcludeSemantics(
                      child: TxnTile(entry: _tileEntry(r)),
                    ),
                    title: _nameOf(r),
                    subtitle: due(r.nextExpected),
                    trailing: AmountText(r.amount, sign: AmountSign.spend),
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
    );
  }
}
