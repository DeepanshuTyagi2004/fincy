import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/states.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';
import 'compare_periods.dart';
import 'insights_providers.dart';

/// Under the Spending overview amount (#98): the pace pill (this month so far
/// against the same days of last month, with a month-end forecast from day
/// [InsightsTokens.forecastFromDay]) and the month's biggest spends. During
/// the first read ([firstReadProvider], #95) the amount above it already says
/// the messages are being read, so this shows nothing.
class SpendInsights extends ConsumerWidget {
  const SpendInsights({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(firstReadProvider)) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final compare = ref.watch(compareProvider(monthSoFarQuery));
    final top = ref.watch(topSpendsProvider);
    if (compare.hasError || top.hasError) {
      return FincyCard(
        child: ErrorState(
          title: l10n.insightsErrorTitle,
          message: l10n.insightsErrorMessage,
          actionLabel: l10n.homeErrorRetry,
          onAction: () => ref
            ..invalidate(compareProvider)
            ..invalidate(topSpendsProvider),
        ),
      );
    }
    final result = compare.value;
    final spends = top.value;
    if (result == null || spends == null) {
      return SizedBox(
        height: Sizes.emptyCardHeight,
        child: LoadingState(message: l10n.insightsLoading),
      );
    }
    if (!result.comparison.a.settled) return const SizedBox.shrink();
    final now = ref.watch(nowProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (spends.isNotEmpty) ...[
          PacePill(comparison: result.comparison, now: now),
          const SizedBox(height: Space.s16),
        ],
        _TopSpends(spends: spends, now: now),
      ],
    );
  }
}

/// How this month's spending so far sits against the same days of last month,
/// and where it is heading by month end.
class PacePill extends StatelessWidget {
  const PacePill({super.key, required this.comparison, required this.now});

  final Comparison comparison;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final ist = istNow(now);
    final lastMonth = DateTime.utc(ist.year, ist.month - 1);
    final lastLength = DateTime.utc(lastMonth.year, lastMonth.month + 1, 0).day;
    final range = l10n.insightsDayRange(
      ist.day < lastLength ? ist.day : lastLength,
      monthShort(lastMonth.month, locale),
    );
    final spend = comparison.a.spend;
    final before = comparison.b.spend;
    final diff = spend.value - before.value;
    final String label;
    var good = false;
    if (before.value == 0) {
      label = l10n.insightsPaceNone(range);
    } else if (diff == 0) {
      label = l10n.insightsPaceSame(range);
    } else {
      good = diff < 0;
      final amount = formatRupees(Paise(diff.abs()));
      label = good
          ? l10n.insightsPaceLess(amount, range)
          : l10n.insightsPaceMore(amount, range);
    }
    // Early in the month a few payments would make the guess swing wildly.
    final forecast = ist.day >= InsightsTokens.forecastFromDay
        ? Paise(
            spend.value *
                DateTime.utc(ist.year, ist.month + 1, 0).day ~/
                ist.day,
          )
        : null;

    return Wrap(
      spacing: Space.s8,
      runSpacing: Space.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DecoratedBox(
          key: const ValueKey('pace-pill'),
          decoration: BoxDecoration(
            color: good ? colors.accentSoft : colors.surface2,
            borderRadius: BorderRadius.circular(Radii.pill),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s12,
              vertical: Space.s8,
            ),
            child: Text(
              label,
              style: text.labelMedium!.copyWith(
                color: good ? colors.accent : colors.text,
              ),
            ),
          ),
        ),
        if (forecast != null)
          Text(
            key: const ValueKey('pace-forecast'),
            l10n.insightsPaceForecast(formatRupees(forecast)),
            style: text.bodySmall!.copyWith(color: colors.text3),
          ),
      ],
    );
  }
}

class _TopSpends extends StatelessWidget {
  const _TopSpends({required this.spends, required this.now});

  final List<TopSpend> spends;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.insightsTopSpendsTitle.toUpperCase(),
            style: text.labelMedium!.copyWith(color: colors.text3),
          ),
        ),
        const SizedBox(height: Space.s4),
        if (spends.isEmpty)
          FincyCard(
            child: SizedBox(
              height: Sizes.emptyCardHeight,
              child: EmptyState(
                icon: Icons.receipt_long_outlined,
                title: l10n.insightsTopSpendsEmptyTitle,
                message: l10n.insightsTopSpendsEmptyMessage,
              ),
            ),
          )
        else
          for (final s in spends) _TopSpendRow(spend: s, now: now),
      ],
    );
  }
}

/// A top spend as the ledger entry its tile draws: the same brand colour,
/// logo slot and initial as a transaction row (#101).
LedgerEntry _tileEntry(TopSpend s) => LedgerEntry(
  id: s.latestTxnId,
  amount: s.total,
  direction: Direction.debit,
  ledgerClass: LedgerClass.spend,
  occurredAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  bank: '',
  method: PaymentMethod.other,
  counterparty: s.payee,
  category: s.category,
  merchantName: s.merchantName,
  merchantId: s.merchantId,
  merchantColor: s.merchantColor,
);

class _TopSpendRow extends StatelessWidget {
  const _TopSpendRow({required this.spend, required this.now});

  final TopSpend spend;
  final DateTime now;

  String _groupRoute() {
    final range = monthSoFarRange(now);
    return periodListRoute(
      range,
      merchantId: spend.merchantId,
      payee: spend.payee.trim().toLowerCase(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tone = txnKindColor(context.fincyColors.txn, TxnKind.spend);
    return ListRow(
      key: ValueKey('top-spend-${spend.latestTxnId}'),
      leading: ExcludeSemantics(child: TxnTile(entry: _tileEntry(spend))),
      title:
          spend.merchantName ??
          // The engine's name for payments with no payee.
          (spend.payee == 'Unknown'
              ? l10n.insightsTopSpendUnnamed
              : spend.payee),
      subtitle: l10n.insightsTopSpendMeta(
        categoryLabel(l10n, spend.category),
        spend.count,
      ),
      trailing: AmountText(
        spend.total,
        sign: AmountSign.spend,
        size: AmountSize.medium,
        color: tone,
      ),
      // One payment opens it; several open just that group's payments, over
      // the month so far Top spends covers.
      onTap: () => context.push(
        spend.count == 1 ? Routes.txn(spend.latestTxnId) : _groupRoute(),
      ),
    );
  }
}
