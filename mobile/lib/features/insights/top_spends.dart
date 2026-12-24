import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';
import 'compare_periods.dart';
import 'insights_providers.dart';

/// The month's biggest spends (#98). During the first read
/// ([firstReadProvider], #95) the amount at the top already says the messages
/// are being read, so this shows nothing.
class SpendInsights extends ConsumerWidget {
  const SpendInsights({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Morph(child: _state(context, ref));
  }

  Widget _state(BuildContext context, WidgetRef ref) {
    if (ref.watch(firstReadProvider)) {
      return const SizedBox.shrink(key: ValueKey('reading'));
    }
    final l10n = AppLocalizations.of(context);
    final top = ref.watch(topSpendsProvider);
    if (top.hasError) {
      return FincyCard(
        key: const ValueKey('error'),
        child: ErrorState(
          title: l10n.insightsErrorTitle,
          message: l10n.insightsErrorMessage,
          actionLabel: l10n.homeErrorRetry,
          onAction: () => ref.invalidate(topSpendsProvider),
        ),
      );
    }
    final spends = top.value;
    if (spends == null) {
      return SizedBox(
        key: const ValueKey('loading'),
        height: Sizes.emptyCardHeight,
        child: LoadingState(message: l10n.insightsLoading),
      );
    }
    return KeyedSubtree(
      key: const ValueKey('data'),
      child: _TopSpends(spends: spends, now: ref.watch(nowProvider)),
    );
  }
}

/// The line under the month's total ([PacePill]), shown once there is
/// something to set it against.
class PaceLine extends ConsumerWidget {
  const PaceLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compareRead = ref.watch(compareProvider(monthSoFarQuery));
    final spendsRead = ref.watch(topSpendsProvider);
    final compare = compareRead.value;
    final spends = spendsRead.value;
    return Reveal(
      loading:
          compareRead.isLoading && !compareRead.hasValue ||
          spendsRead.isLoading && !spendsRead.hasValue,
      child:
          compare == null ||
              !compare.comparison.a.settled ||
              spends == null ||
              spends.isEmpty
          ? null
          : PacePill(
              comparison: compare.comparison,
              now: ref.watch(nowProvider),
            ),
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
    if (before.value == 0) {
      label = l10n.insightsPaceNone(range);
    } else if (diff == 0) {
      label = l10n.insightsPaceSame(range);
    } else {
      final amount = formatRupees(Paise(diff.abs()), paise: false);
      label = diff < 0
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          key: const ValueKey('pace-pill'),
          label,
          style: FincyType.p.copyWith(color: colors.soft),
        ),
        if (forecast != null)
          Text(
            key: const ValueKey('pace-forecast'),
            l10n.insightsPaceForecast(formatRupees(forecast, paise: false)),
            style: FincyType.s.copyWith(color: colors.soft),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.insightsTopSpendsTitle),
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
        paise: false,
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
