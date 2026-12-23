import 'dart:math' as math;
import 'dart:ui';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/auth/entitlement.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/rings_tokens.dart';
import '../../app/theme/save_more_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/chart_tap.dart';
import '../../widgets/dot_arc.dart';
import '../../widgets/dot_digits.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../sorting/uncategorised_line.dart';
import 'insights_providers.dart';
import 'save_tip_card.dart';
import 'tip_copy.dart';

/// "Save more" (#97, #99): what the user could keep each month, the savings
/// rate with and without the tips, and the tips themselves with the payments
/// behind each. Free sees the top three open and the rest blurred with their
/// count and combined amount; the headline counts every tip. Premium sees all.
class SaveMorePage extends ConsumerWidget {
  const SaveMorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final report = ref.watch(savingsReportProvider);
    Widget fill(Widget state) =>
        SliverFillRemaining(hasScrollBody: true, child: state);
    final now = ref.watch(nowProvider);
    return FincyScaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: FincyScreenHeader(title: l10n.saveTitle)),
          // Pinned under the header, for the last complete IST month: it stays
          // put while the tips scroll (#156).
          PinnedHeaderSliver(
            child: UncategorisedLine(
              period: (
                fromUtc: istMonthStartUtc(now, monthsBack: 1),
                toUtc: istMonthStartUtc(now),
              ),
            ),
          ),
          ...report.whenKept(
            loading: () => [fill(LoadingState(message: l10n.saveLoading))],
            error: (_, _) => [
              fill(
                ErrorState(
                  title: l10n.saveErrorTitle,
                  message: l10n.saveErrorMessage,
                  actionLabel: l10n.homeErrorRetry,
                  onAction: () => ref.invalidate(savingsReportProvider),
                ),
              ),
            ],
            data: (r) => _content(context, ref, r),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    WidgetRef ref,
    SavingsReport report,
  ) {
    final l10n = AppLocalizations.of(context);
    if (!report.settled) {
      return [const SliverFillRemaining(child: ReadingState())];
    }
    if (report.tips.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: true,
          child: EmptyState(
            title: l10n.saveEmptyTitle,
            message: l10n.saveEmptyMessage,
          ),
        ),
      ];
    }
    final premium = ref.watch(entitlementProvider).premium;
    // A tip dismissed this month keeps its free place (#211).
    final places = math.max(
      0,
      SaveMoreTokens.freeTips - report.dismissedThisMonth,
    );
    final open = premium ? report.tips : report.tips.take(places).toList();
    final locked = report.tips.skip(open.length).toList();
    final total = report.totalMonthly.value;
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Space.screen),
        sliver: SliverList.list(
          children: [
            _Hero(
              report: report,
              // Only payments behind tips the user can open (#99).
              evidenceIds: {for (final t in open) ...t.evidenceTxnIds}.toList(),
            ),
            for (final tip in open) ...[
              const SizedBox(height: Space.s16),
              SaveTipCard(
                key: ValueKey(tip.id),
                tip: tip,
                share: tip.monthlySaving.value / total,
                onSeePayments: () => context.push(
                  Routes.transactionsFiltered(
                    ids: tip.evidenceTxnIds,
                    title: tipCopy(l10n, tip).title,
                  ),
                ),
                onDismiss: () => _dismiss(ref, tip),
              ),
            ],
            if (open.isEmpty) ...[
              const SizedBox(height: Space.s16),
              Text(
                l10n.saveNoFreeTips,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                  color: context.fincyColors.text2,
                ),
              ),
            ],
            if (locked.isNotEmpty) ...[
              const SizedBox(height: Space.s16),
              _LockedTips(tips: locked),
            ],
            SizedBox(height: FincyContentInset.of(context) + Space.s16),
          ],
        ),
      ),
    ];
  }

  /// "Not for me": gone now, and kept gone by the engine.
  Future<void> _dismiss(WidgetRef ref, SavingsTip tip) async {
    await ref
        .read(engineProvider)
        .dismissTip(tip.id, nowUtc: ref.read(nowProvider));
    ref.invalidate(savingsReportProvider);
  }
}

/// The headline: the monthly amount in dot digits and, when last month had
/// income, the savings gauge.
class _Hero extends StatelessWidget {
  const _Hero({required this.report, required this.evidenceIds});

  final SavingsReport report;

  /// The payments behind the tips the user can open, for the gauge tap.
  final List<int> evidenceIds;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final amount = formatRupees(report.totalMonthly);
    // The rupee sign and the digits, split because the digits are drawn as dots.
    final symbol = amount.substring(0, 1);
    final digits = amount.substring(1);
    final now = report.savingsRate;
    final reach = report.couldReach;
    return FincyCard(
      selected: true,
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.saveHeroLabel.toUpperCase(),
            style: text.labelMedium!.copyWith(color: colors.accent),
          ),
          const SizedBox(height: Space.s16),
          Semantics(
            label: l10n.saveHeroSemantics(amount),
            excludeSemantics: true,
            // The whole line shrinks to fit, so a large amount or large text
            // never overflows.
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      symbol,
                      style: text.headlineMedium!.copyWith(
                        color: colors.accent,
                      ),
                    ),
                    const SizedBox(width: Space.s8),
                    DotDigits(digits, on: colors.accent),
                    const SizedBox(width: Space.s8),
                    Text(
                      l10n.saveHeroUnit,
                      style: text.bodySmall!.copyWith(color: colors.text2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (now != null && reach != null) ...[
            const SizedBox(height: Space.s16),
            _Gauge(
              now: now,
              reach: reach,
              tipCount: report.tips.length,
              evidenceIds: evidenceIds,
            ),
          ],
        ],
      ),
    );
  }
}

/// The savings rate now (accent dots) and with every tip followed (lit dots).
class _Gauge extends StatelessWidget {
  const _Gauge({
    required this.now,
    required this.reach,
    required this.tipCount,
    required this.evidenceIds,
  });

  /// Every payment behind the tips the user can open, for the tap (#106).
  final List<int> evidenceIds;

  final int now;
  final int reach;
  final int tipCount;

  /// A rate as a number of the gauge's dots; a loss counts as none.
  int _dots(int percent) =>
      (SaveMoreTokens.gaugeDots *
              percent.clamp(0, SaveMoreTokens.percentMax) /
              SaveMoreTokens.percentMax)
          .round();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    // A loss is money spent over what came in, never "kept -40%".
    final sentence = now >= 0
        ? l10n.saveGaugeText(now, tipCount, reach)
        : reach < 0
        ? l10n.saveGaugeTextCut(-now, tipCount, -reach)
        : l10n.saveGaugeTextKeep(-now, tipCount, reach);
    final label = now >= 0 ? l10n.saveGaugeSemantics(now, reach) : sentence;
    final dial = Stack(
      alignment: Alignment.center,
      children: [
        DotArc(
          total: SaveMoreTokens.gaugeDots,
          lit: _dots(reach),
          teal: _dots(now),
          radius: SaveMoreTokens.gaugeRadius,
        ),
        SizedBox.square(
          dimension: SaveMoreTokens.gaugeInner,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  reach < 0 ? l10n.saveGaugeOver(-reach) : '$reach%',
                  style: text.titleLarge,
                ),
                Text(
                  now < 0
                      ? l10n.saveGaugeNowOver(-now)
                      : l10n.saveGaugeNow(now),
                  style: text.labelSmall!.copyWith(color: colors.text2),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    return Row(
      children: [
        // With no open tip there are no payments to show.
        if (evidenceIds.isEmpty)
          Semantics(label: label, excludeSemantics: true, child: dial)
        else
          ChartTap(
            label: label,
            hint: l10n.chartOpensPayments,
            onTap: (_, _) => context.push(
              Routes.transactionsFiltered(
                ids: evidenceIds,
                title: l10n.saveTitle,
              ),
            ),
            child: dial,
          ),
        const SizedBox(width: Space.s16),
        Expanded(
          child: Text(
            sentence,
            style: text.bodyMedium!.copyWith(color: colors.text2),
          ),
        ),
      ],
    );
  }
}

/// The tips a Free user cannot open: their titles and amounts blurred, with
/// their count, combined monthly amount and an Unlock button over them.
class _LockedTips extends StatelessWidget {
  const _LockedTips({required this.tips});

  final List<SavingsTip> tips;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final sum = combinedSaving(tips);
    // The card's own colour over the blurred rows, so the text reads.
    final veil = colors.litCard.top.withValues(alpha: LockTokens.veilAlpha);
    return FincyCard(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card),
        child: Stack(
          children: [
            ExcludeSemantics(
              child: ExcludeFocus(
                child: IgnorePointer(
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(
                      sigmaX: LockTokens.previewBlur,
                      sigmaY: LockTokens.previewBlur,
                    ),
                    child: Column(
                      children: [
                        for (final tip in tips)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.screen,
                              vertical: Space.s12,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tipCopy(l10n, tip).title,
                                    style: text.bodyLarge,
                                  ),
                                ),
                                const SizedBox(width: Space.s12),
                                Text(
                                  formatRupees(tip.monthlySaving),
                                  style: text.titleMedium!.copyWith(
                                    color: colors.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(child: ColoredBox(color: veil)),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: SaveMoreTokens.lockedMinHeight,
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(Space.s24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.saveLockedSummary(tips.length, formatRupees(sum)),
                        textAlign: TextAlign.center,
                        style: text.titleMedium,
                      ),
                      const SizedBox(height: Space.s12),
                      FincyButton(
                        label: l10n.lockedUnlock,
                        icon: Icons.lock_outline_rounded,
                        expand: stackButtons(context),
                        onPressed: () => context.push(Routes.paywall),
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
