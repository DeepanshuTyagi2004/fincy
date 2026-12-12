import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import 'split_how.dart' show SplitHowPerson;
import 'split_math.dart';
import 'split_plan.dart';

String _money(int paise) => formatRupees(Paise(paise), paise: paise % 100 != 0);

/// The four plans most two-person splits are, as a 2x2 grid of selectable
/// cards: who paid, and equally or owed everything. Each card's sub-line is
/// worked out from [total] in paise. One tap hands the plan back through
/// [onPick] and the host returns to the form.
class SplitQuickCards extends StatelessWidget {
  const SplitQuickCards({
    super.key,
    required this.other,
    required this.total,
    required this.current,
    required this.onPick,
  });

  final SplitHowPerson other;
  final int total;
  final SplitPlan current;
  final ValueChanged<SplitPlan> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final half = equalShares(total, 2);
    final cards = <(String, String, String, SplitPlan)>[
      (
        'you-paid',
        l10n.splitQuickYouPaid,
        l10n.splitQuickOwes(other.name, _money(half[1])),
        const SplitPlan(),
      ),
      (
        'you-owed',
        l10n.splitQuickYouOwed,
        l10n.splitQuickOwes(other.name, _money(total)),
        SplitPlan(
          type: SplitType.exact,
          inputs: {'me': 0, other.id: total},
          owedBy: other.id,
        ),
      ),
      // Only a person on Fincy can be the payer.
      if (other.onFincy) ...[
        (
          'they-paid',
          l10n.splitQuickTheyPaid(other.name),
          l10n.splitQuickYouOwe(_money(half[0])),
          SplitPlan(payerId: other.id),
        ),
        (
          'they-owed',
          l10n.splitQuickTheyOwed(other.name),
          l10n.splitQuickYouOwe(_money(total)),
          SplitPlan(
            type: SplitType.exact,
            payerId: other.id,
            inputs: {'me': total, other.id: 0},
            owedBy: 'me',
          ),
        ),
      ],
    ];
    // Two cards (the other is not on Fincy) or four: rows are always full.
    Widget cell(int i) => _QuickCard(
      key: ValueKey('split-how-quick-${cards[i].$1}'),
      title: cards[i].$2,
      line: cards[i].$3,
      selected: _same(cards[i].$4, current),
      onTap: () => onPick(cards[i].$4),
    );
    return Column(
      children: [
        for (var row = 0; row < cards.length; row += 2) ...[
          if (row > 0) const SizedBox(height: Space.s8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cell(row)),
                const SizedBox(width: Space.s8),
                Expanded(child: cell(row + 1)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static bool _same(SplitPlan a, SplitPlan b) =>
      a.type == b.type &&
      a.payerId == b.payerId &&
      a.owedBy == b.owedBy &&
      a.out.isEmpty == b.out.isEmpty &&
      mapEquals(a.inputs, b.inputs);
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({
    super.key,
    required this.title,
    required this.line,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String line;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: '$title. $line',
      child: FincyCard(
        selected: selected,
        onTap: onTap,
        padding: const EdgeInsets.all(Space.s12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(title, style: text.titleSmall),
              const SizedBox(height: Space.s4),
              Text(
                line,
                style: text.bodySmall!.copyWith(
                  color: selected ? colors.accent : colors.text2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "More ways": the line between the quick cards and the full step.
class SplitMoreWays extends StatelessWidget {
  const SplitMoreWays({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Row(
      children: [
        Expanded(child: Divider(color: colors.surface3)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s12),
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall!.copyWith(color: colors.text2),
          ),
        ),
        Expanded(child: Divider(color: colors.surface3)),
      ],
    );
  }
}
