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
import '../../widgets/chart_tap.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/rings.dart';
import '../../widgets/states.dart';
import '../sorting/uncategorised_line.dart';
import 'premium_header.dart';
import 'premium_previews.dart';
import 'trends_data.dart';

/// Trends (Premium, decision #66): twelve months of spending as a dot chart
/// and the latest month's cash flow, all from the on-phone engine. A Free
/// user sees a locked card that opens the paywall.
class TrendsPage extends ConsumerWidget {
  const TrendsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final premium = ref.watch(entitlementProvider).premium;
    // The header and the line stay put; the rings scroll under them.
    return FincyScaffold(
      body: Column(
        children: [
          PremiumHeader(title: l10n.trendsTitle),
          // Premium only, and not before the ledger is read (#95).
          if (premium && !ref.watch(firstReadProvider))
            UncategorisedLine(period: trendsRange(ref.watch(nowProvider))),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: Space.screen,
                right: Space.screen,
                bottom: FincyContentInset.of(context) + Space.s16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: Space.s8),
                  if (premium)
                    const _TrendsBody()
                  else
                    LockedCard(
                      title: l10n.trendsLockedTitle,
                      benefit: l10n.trendsLockedBenefit,
                      onUnlock: () => context.push(Routes.paywall),
                      preview: const TrendsLockPreview(),
                      compare: (
                        l10n.trendsCompareFree,
                        l10n.trendsComparePremium,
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

class _TrendsBody extends ConsumerWidget {
  const _TrendsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Every bar and figure is a total: none during the first read (#95).
    if (ref.watch(firstReadProvider)) {
      return const SizedBox(
        height: Sizes.emptyCardHeight,
        child: ReadingState(),
      );
    }
    return ref
        .watch(trendsProvider)
        .whenKept(
          loading: () => SizedBox(
            height: Sizes.emptyCardHeight,
            child: LoadingState(message: l10n.trendsLoading),
          ),
          error: (_, _) => SizedBox(
            height: Sizes.emptyCardHeight + Space.s48,
            child: ErrorState(
              title: l10n.trendsErrorTitle,
              message: l10n.trendsErrorMessage,
              actionLabel: l10n.homeErrorRetry,
              onAction: () => ref.invalidate(trendsProvider),
            ),
          ),
          data: (months) =>
              months.every((m) => m.spend.value == 0 && m.income.value == 0)
              ? const _TrendsEmpty()
              : _TrendsData(months: months),
        );
  }
}

class _TrendsData extends StatelessWidget {
  const _TrendsData({required this.months});

  final List<MonthTotals> months;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final current = months.last;
    final total = months.fold(const Paise(0), (sum, m) => sum + m.spend);
    final peak = months.fold(
      0,
      (p, m) => m.spend.value > p ? m.spend.value : p,
    );
    // Each bar lights 0..rows dots; any spend lights at least one.
    final bars = [
      for (final m in months)
        m.spend.value == 0
            ? 0
            : (m.spend.value * PremiumTokens.barRows / peak).ceil(),
    ];
    final flowMax = current.income.value > current.spend.value
        ? current.income.value
        : current.spend.value;
    final left = current.income.value - current.spend.value;
    final monthLabel = monthName(current.month, locale);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Entrance(
          index: 0,
          child: Center(
            child: Rings(
              size: PremiumTokens.trendsRings,
              ringCount: 2,
              // Held inside the inner ring: the caption wraps and the amount
              // shrinks rather than cross the dashed line.
              center: SizedBox(
                width: PremiumTokens.trendsCentre,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: PremiumTokens.trendsCentre,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.trendsSpentInYear,
                          textAlign: TextAlign.center,
                          style: text.bodySmall!.copyWith(color: colors.text2),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: AmountText(
                            total,
                            sign: _signOf(total, AmountSign.spend),
                            size: AmountSize.large,
                            alignment: Alignment.center,
                          ),
                        ),
                      ],
                    ),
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
            padding: FincyCard.inset,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(l10n.trendsEachMonth, style: text.titleLarge),
                ),
                const SizedBox(height: Space.s16),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // A tap on a bar opens that month's calendar (#106).
                        ChartTap(
                          label: l10n.trendsBarsLabel,
                          hint: l10n.chartOpensCalendar,
                          onTap: (p, size) {
                            final m =
                                months[slotOf(p.dx, size.width, months.length)];
                            context.push(Routes.calendarOf(m.year, m.month));
                          },
                          child: DotMatrix.bars(
                            bars,
                            semanticsLabel: l10n.trendsBarsLabel,
                            rows: PremiumTokens.barRows,
                            accentIndex: bars.length - 1,
                            step: PremiumTokens.barStep,
                            radius: PremiumTokens.barRadius,
                          ),
                        ),
                        const SizedBox(height: Space.s8),
                        ExcludeSemantics(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final (i, m) in months.indexed)
                                SizedBox(
                                  width: PremiumTokens.barStep,
                                  child: Text(
                                    monthName(m.month, locale).characters.first,
                                    textAlign: TextAlign.center,
                                    style: text.labelSmall!.copyWith(
                                      color: i == months.length - 1
                                          ? colors.accent
                                          : colors.text3,
                                      fontWeight: i == months.length - 1
                                          ? FontWeight.w600
                                          : null,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Space.s12),
                Row(
                  children: [
                    Expanded(child: Text(monthLabel, style: text.bodyMedium)),
                    Flexible(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: AmountText(
                          current.spend,
                          sign: _signOf(current.spend, AmountSign.spend),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s16),
        Entrance(
          index: 2,
          child: FincyCard(
            padding: FincyCard.inset,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.trendsCashFlow(monthLabel),
                    style: text.titleLarge,
                  ),
                ),
                const SizedBox(height: Space.s8),
                _FlowRow(
                  label: l10n.trendsMoneyIn,
                  amount: current.income,
                  sign: AmountSign.income,
                  icon: Icons.south_west_rounded,
                  lit: flowLitDots(
                    current.income.value,
                    flowMax,
                    PremiumTokens.flowDots,
                  ),
                ),
                _FlowRow(
                  label: l10n.trendsMoneyOut,
                  amount: current.spend,
                  sign: AmountSign.spend,
                  icon: Icons.north_east_rounded,
                  lit: flowLitDots(
                    current.spend.value,
                    flowMax,
                    PremiumTokens.flowDots,
                  ),
                ),
                _LeftOverRow(
                  label: left < 0 ? l10n.trendsOverspent : l10n.trendsLeftOver,
                  amount: Paise(left.abs()),
                  // "Overspent" already says which way it went.
                  sign: left > 0 ? AmountSign.income : AmountSign.none,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// [sign] for a non-zero [amount]; none for zero, which is neither spent
/// nor received ("₹0", never "−₹0").
AmountSign _signOf(Paise amount, AmountSign sign) =>
    amount.value == 0 ? AmountSign.none : sign;

/// No spending or income in the last twelve months: the rings hero with a
/// chart icon and what will fill the screen, in place of empty charts.
class _TrendsEmpty extends StatelessWidget {
  const _TrendsEmpty();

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
              size: PremiumTokens.trendsRings,
              ringCount: 2,
              center: ExcludeSemantics(
                child: Icon(
                  Icons.bar_chart_rounded,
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
              l10n.trendsEmptyTitle,
              textAlign: TextAlign.center,
              style: text.titleLarge,
            ),
          ),
          const SizedBox(height: Space.s8),
          Text(
            l10n.trendsEmptyMessage,
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(color: colors.text2),
          ),
        ],
      ),
    );
  }
}

/// One cash-flow line: icon tile, label and amount, with a row of dots under
/// it showing its size against the larger of in and out (prototype `dmRow`).
class _FlowRow extends StatelessWidget {
  const _FlowRow({
    required this.label,
    required this.amount,
    required this.sign,
    required this.lit,
    this.icon,
  });

  final String label;
  final Paise amount;
  final AmountSign sign;
  final IconData? icon;

  /// Dots lit in the row.
  final int lit;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final dots = PremiumTokens.flowDots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListRow(
          icon: icon,
          title: label,
          trailing: AmountText(amount, sign: _signOf(amount, sign)),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: DotMatrix.bars(
              [for (var i = 0; i < dots; i++) i < lit ? 1 : 0],
              semanticsLabel: '',
              rows: 1,
              step: PremiumTokens.flowStep,
              radius: PremiumTokens.flowRadius,
              on: sign == AmountSign.income ? colors.income : colors.spend,
            ),
          ),
        ),
      ],
    );
  }
}

/// "Left over" line: label and amount, no icon or dots.
class _LeftOverRow extends StatelessWidget {
  const _LeftOverRow({
    required this.label,
    required this.amount,
    required this.sign,
  });

  final String label;
  final Paise amount;
  final AmountSign sign;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s16),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.text2),
          ),
        ),
        Flexible(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AmountText(amount, sign: sign),
          ),
        ),
      ],
    ),
  );
}
