import 'package:flutter/material.dart';

import '../../app/theme/frame_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/premium_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../transactions/transaction_filter.dart' show freeHistoryMonths;
import '../../widgets/silk.dart';
import '../../widgets/silk_panel.dart';

/// What Free and Premium hold, for the Plan page and the comparison sheet.
/// Every line stands for a gate in the code (or decision #65/#66): add one
/// only with its gate.
///
/// The split limits mirror `FREE_DAILY_SPLITS` and
/// `FREE_DAILY_SPLITS_WITH_TICKET` in the backend's `splits.service.ts`,
/// which alone decides.
const freeDailySplits = 3;
const waitDailySplits = 2;

/// The five things the paywall sells.
List<String> premiumFeatures(AppLocalizations l10n) => [
  l10n.paywallFeatureHistory,
  l10n.paywallFeatureTrends,
  l10n.paywallFeatureBudgets,
  l10n.paywallFeatureRecurring,
  l10n.paywallFeatureSplits,
];

/// Ticked lines in [ink].
class FeatureTicks extends StatelessWidget {
  const FeatureTicks({super.key, required this.ink});

  final Color ink;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final f in premiumFeatures(AppLocalizations.of(context)))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.check_rounded,
                  size: Sizes.tileIcon,
                  color: ink,
                ),
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Text(f, style: FincyType.p.copyWith(color: ink)),
              ),
            ],
          ),
        ),
    ],
  );
}

/// The paywall's "Compare": what Premium adds, then what Free keeps.
Future<void> showPlanCompare(
  BuildContext context, {
  required String yearly,
  required String monthly,
}) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<void>(
    context,
    title: l10n.planCompareTitle,
    builder: (context) {
      final colors = context.fincyColors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SilkPanel(
            pigment: Pigments.plain,
            flow: SilkFlow.veils,
            child: Builder(
              builder: (context) {
                final ink = context.fincyColors.text;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: Space.s48),
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: FrameTokens.posterMaxScale,
                      child: Text(
                        l10n.planPremium,
                        style: FincyType.say34.copyWith(color: ink),
                      ),
                    ),
                    Text(
                      l10n.planComparePrices(yearly, monthly),
                      style: FincyType.p.copyWith(
                        color: context.fincyColors.soft,
                      ),
                    ),
                    const SizedBox(height: Space.s16),
                    FeatureTicks(ink: ink),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: Space.s16),
          Semantics(
            header: true,
            child: Text(
              l10n.planFreeKeeps,
              style: FincyType.body.copyWith(color: colors.text),
            ),
          ),
          for (final line in [
            l10n.planKeepHome,
            l10n.planKeepPayments(freeHistoryMonths),
            l10n.planKeepSorting,
            l10n.planKeepInsights,
            l10n.planKeepBudget,
            l10n.planKeepSplits(freeDailySplits, waitDailySplits),
          ])
            Padding(
              padding: const EdgeInsets.only(top: Space.s12),
              child: Text(
                line,
                style: FincyType.p.copyWith(color: colors.soft),
              ),
            ),
        ],
      );
    },
  );
}

/// Free against Premium, line by line. [premium] says which column is yours.
class PlanTable extends StatelessWidget {
  const PlanTable({super.key, required this.premium});

  final bool premium;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    // Null is "not included", '' is a tick.
    final rows = <(String, String?, String?)>[
      (l10n.planTableHome, '', ''),
      (l10n.planKeepSorting, '', ''),
      (l10n.planTableInsights, '', ''),
      (l10n.planKeepBudget, '', ''),
      (
        l10n.planUsageHistory,
        l10n.planTableMonths(freeHistoryMonths),
        l10n.planTableAll,
      ),
      (l10n.planTableTrends, null, ''),
      (l10n.planTableYear, null, ''),
      (l10n.planTableCategory, null, ''),
      (l10n.planTableRecurring, null, ''),
      (l10n.planTableExport, null, ''),
      (
        l10n.planTableSplits,
        l10n.planTableSplitsFree(freeDailySplits, waitDailySplits),
        l10n.planTableNoLimit,
      ),
    ];
    Widget line(Widget what, Widget free, Widget paid, Color rule) =>
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: rule)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Sizes.pillHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s8),
              child: Row(
                children: [
                  Expanded(flex: PremiumTokens.tableWhat, child: what),
                  const SizedBox(width: Space.s8),
                  Expanded(flex: PremiumTokens.tableValue, child: free),
                  Expanded(flex: PremiumTokens.tableValue, child: paid),
                ],
              ),
            ),
          ),
        );
    Text words(String t, {Color? color, TextAlign align = TextAlign.end}) =>
        Text(
          t,
          textAlign: align,
          style: FincyType.p.copyWith(color: color ?? colors.text),
        );
    // A column's one word shrinks rather than break in two.
    Widget head(String t, Color color) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerEnd,
      child: words(t, color: color),
    );
    Widget value(String? v, String column) => Semantics(
      label:
          '$column: '
          '${v == null
              ? l10n.planNotIncluded
              : v.isEmpty
              ? l10n.planIncluded
              : v}',
      excludeSemantics: true,
      child: v != null && v.isEmpty
          ? Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Icon(
                Icons.check_rounded,
                size: Sizes.tileIcon,
                color: colors.text,
              ),
            )
          : words(v ?? '–'),
    );
    final free = premium ? l10n.planFree : l10n.planTableYours;
    final paid = premium ? l10n.planTableYours : l10n.planPremium;
    return Column(
      children: [
        line(
          words(l10n.planTableWhat, color: colors.soft, align: TextAlign.start),
          head(free, premium ? colors.soft : colors.text),
          head(paid, premium ? colors.text : colors.soft),
          colors.text,
        ),
        for (final (what, a, b) in rows)
          MergeSemantics(
            child: line(
              words(what, align: TextAlign.start),
              value(a, free),
              value(b, paid),
              colors.line,
            ),
          ),
      ],
    );
  }
}
