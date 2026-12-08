import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import 'linked_providers.dart';

/// A group's net as an amount in the linked colour: signed by its direction,
/// or "Settled · ₹0" when the payments cancel out (#105).
class LinkedNetAmount extends StatelessWidget {
  const LinkedNetAmount({
    super.key,
    required this.net,
    required this.direction,
    this.size = AmountSize.medium,
    this.alignment = AlignmentDirectional.centerEnd,
  });

  final Paise net;
  final Direction direction;
  final AmountSize size;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => AmountText(
    net,
    size: size,
    alignment: alignment,
    color: context.fincyColors.txn.linked,
    sign: switch (direction) {
      Direction.debit => AmountSign.spend,
      Direction.credit => AmountSign.income,
      Direction.unknown => AmountSign.none,
    },
    prefix: direction == Direction.unknown
        ? AppLocalizations.of(context).linkedSettledPrefix
        : '',
  );
}

/// "These look like one payment" (#105): the person, each payment with its
/// own signed amount, the net, and Club or Keep separate. Shown for the newest
/// suggestion; [moreCount] others wait behind "+N more".
class LinkSuggestionCard extends StatelessWidget {
  const LinkSuggestionCard({
    super.key,
    required this.suggestion,
    required this.onClub,
    required this.onKeepSeparate,
    this.moreCount = 0,
    this.onMore,
  });

  final LinkSuggestion suggestion;
  final VoidCallback onClub;
  final VoidCallback onKeepSeparate;

  /// Suggestions beyond this one; "+N more" shows when above zero.
  final int moreCount;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final club = FincyButton(
      key: const ValueKey('link-club'),
      label: l10n.linkedClub,
      onPressed: onClub,
    );
    final keep = FincyButton(
      key: const ValueKey('link-keep'),
      label: l10n.linkedKeepSeparate,
      kind: FincyButtonKind.secondary,
      onPressed: onKeepSeparate,
    );
    return Semantics(
      container: true,
      label: l10n.linkedCardSemantics(
        suggestion.counterparty,
        suggestion.members.length,
      ),
      child: FincyCard(
        padding: FincyCard.inset,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Icon(Icons.link_rounded, color: colors.txn.linked),
                ),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Text(l10n.linkedCardTitle, style: text.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: Space.s4),
            Text(
              suggestion.counterparty,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s12),
            for (final m in suggestion.members)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatIstDate(m.occurredAt),
                        style: text.bodyMedium!.copyWith(color: colors.text2),
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    AmountText(
                      m.amount,
                      size: AmountSize.small,
                      sign: m.direction == Direction.credit
                          ? AmountSign.income
                          : AmountSign.spend,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: Space.s8),
            Row(
              children: [
                Expanded(child: Text(l10n.linkedNet, style: text.titleSmall)),
                const SizedBox(width: Space.s12),
                LinkedNetAmount(
                  net: suggestion.net,
                  direction: suggestion.netDirection,
                ),
              ],
            ),
            const SizedBox(height: Space.s16),
            if (stackButtons(context)) ...[
              club,
              const SizedBox(height: Space.s12),
              keep,
            ] else
              Row(
                children: [
                  Expanded(child: club),
                  const SizedBox(width: Space.s12),
                  Expanded(child: keep),
                ],
              ),
            if (moreCount > 0)
              FincyButton(
                key: const ValueKey('link-more'),
                label: l10n.linkedMore(moreCount),
                kind: FincyButtonKind.text,
                onPressed: onMore,
              ),
          ],
        ),
      ),
    );
  }
}

/// The newest suggestion as a [LinkSuggestionCard] wired to the engine, with
/// "+N more" opening the list; nothing at all while there is none (#105).
class LinkSuggestionSection extends ConsumerWidget {
  const LinkSuggestionSection({super.key, this.padding = EdgeInsets.zero});

  /// Space around the card, only while it shows.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(linkSuggestionsProvider).value;
    if (all == null || all.isEmpty) return const SizedBox.shrink();
    final s = all.first;
    return Padding(
      padding: padding,
      // Full width inside the left-aligned columns of Home and Insights.
      child: SizedBox(
        width: double.infinity,
        child: LinkSuggestionCard(
          suggestion: s,
          moreCount: all.length - 1,
          onMore: () => context.push(Routes.linked),
          onClub: () => answerLink(context, ref, (e) => e.clubGroup(s.id)),
          onKeepSeparate: () =>
              answerLink(context, ref, (e) => e.keepSeparate(s.id)),
        ),
      ),
    );
  }
}
