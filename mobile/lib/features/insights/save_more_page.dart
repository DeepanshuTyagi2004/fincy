import 'dart:math' as math;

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
import '../../app/theme/fincy_type.dart';
import '../../app/theme/save_more_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/chart_tap.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../sorting/uncategorised_line.dart';
import 'insights_providers.dart';
import 'save_tip_card.dart';
import 'tip_copy.dart';
import '../../widgets/poster_text.dart';

/// "Save more" (#97, #99): the largest saving on its category's colour, the
/// other tips with the payments behind each, and what they all come to. Free
/// sees the top three open and the rest locked with their count and combined
/// amount; the closing total counts every tip. Premium sees all.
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
    final biggest = open.isEmpty
        ? null
        : open.reduce(
            (a, b) => b.monthlySaving.value > a.monthlySaving.value ? b : a,
          );
    final rest = [
      for (final t in open)
        if (t != biggest) t,
    ];
    void see(SavingsTip tip) => context.push(
      Routes.transactionsFiltered(
        ids: tip.evidenceTxnIds,
        title: tipCopy(l10n, tip).title,
      ),
    );
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Space.screen),
        sliver: SliverList.list(
          children: [
            const SizedBox(height: Space.s12),
            // A dismissed tip makes way for the next one.
            Morph(
              child: KeyedSubtree(
                key: ValueKey(biggest?.id),
                child: biggest != null
                    ? BiggestTipCard(
                        key: ValueKey(biggest.id),
                        tip: biggest,
                        onSeePayments: () => see(biggest),
                        onDismiss: () => _dismiss(ref, biggest),
                        onSetBudget: switch (tipPick(biggest)) {
                          null => null,
                          final pick => () => context.push(
                            Routes.budgetNewFor(pick),
                          ),
                        },
                      )
                    : Text(
                        l10n.saveNoFreeTips,
                        style: FincyType.p.copyWith(
                          color: context.fincyColors.soft,
                        ),
                      ),
              ),
            ),
            Reveal(
              child: rest.isEmpty
                  ? null
                  : MorphSize(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: Space.s24),
                          SectionHeader(
                            title: l10n.saveAlsoWorth,
                            total: l10n.saveAlsoTotal(
                              formatRupees(combinedSaving(rest)),
                            ),
                          ),
                          for (final tip in rest)
                            SaveTipCard(
                              key: ValueKey(tip.id),
                              tip: tip,
                              onSeePayments: () => see(tip),
                              onDismiss: () => _dismiss(ref, tip),
                            ),
                        ],
                      ),
                    ),
            ),
            if (locked.isNotEmpty) ...[
              const SizedBox(height: Space.s24),
              _LockedTips(tips: locked),
            ],
            const SizedBox(height: Space.s24),
            _Outcome(
              report: report,
              // Only payments behind tips the user can open (#99).
              evidenceIds: {for (final t in open) ...t.evidenceTxnIds}.toList(),
            ),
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

/// What all the tips come to (#99) and, when last month had income, the
/// savings rate with and without them. A tap lists the payments behind the
/// open ones (#106).
class _Outcome extends StatelessWidget {
  const _Outcome({required this.report, required this.evidenceIds});

  final SavingsReport report;
  final List<int> evidenceIds;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final now = report.savingsRate;
    final reach = report.couldReach;
    // A loss is money spent over what came in, never "kept -40%".
    final sentence = now == null || reach == null
        ? null
        : now >= 0
        ? l10n.saveGaugeText(now, report.tips.length, reach)
        : reach < 0
        ? l10n.saveGaugeTextCut(-now, report.tips.length, -reach)
        : l10n.saveGaugeTextKeep(-now, report.tips.length, reach);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterText(
          l10n.saveHeroSemantics(formatRupees(report.totalMonthly)),
          style: FincyType.say26.copyWith(color: colors.text),
        ),
        if (sentence != null) ...[
          const SizedBox(height: Space.s8),
          Text(sentence, style: FincyType.p.copyWith(color: colors.soft)),
        ],
      ],
    );
    // With no open tip there are no payments to show.
    if (evidenceIds.isEmpty) return body;
    return ChartTap(
      key: const ValueKey('save-outcome'),
      label: [
        l10n.saveHeroSemantics(formatRupees(report.totalMonthly)),
        ?sentence,
      ].join('. '),
      hint: l10n.chartOpensPayments,
      onTap: (_, _) => context.push(
        Routes.transactionsFiltered(ids: evidenceIds, title: l10n.saveTitle),
      ),
      child: body,
    );
  }
}

/// The tips a Free user cannot open: their count and combined monthly amount,
/// with their titles faint behind the Unlock button.
class _LockedTips extends StatelessWidget {
  const _LockedTips({required this.tips});

  final List<SavingsTip> tips;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LockedCard(
      title: l10n.saveLockedSummary(
        tips.length,
        formatRupees(combinedSaving(tips)),
      ),
      benefit: l10n.saveLockedBenefit,
      onUnlock: () => context.push(Routes.paywall),
      preview: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final tip in tips)
            ListRow(
              title: tipCopy(l10n, tip).title,
              trailing: Text(formatRupees(tip.monthlySaving)),
            ),
        ],
      ),
    );
  }
}
