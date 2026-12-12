import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/reveal.dart';
import '../insights/pattern_rows.dart';
import 'linked_providers.dart';
import 'open_payment_body.dart';

/// How many days the payments span, first to last, at least 1.
int linkSpanDays(List<LedgerEntry> members) {
  final span = members.last.occurredAt.difference(members.first.occurredAt);
  return math.max(1, (span.inHours / 24).ceil());
}

/// Credits minus debits of [members], as a positive amount and its side.
(Paise, Direction) linkNet(Iterable<LedgerEntry> members) {
  var net = 0;
  for (final m in members) {
    net += m.direction == Direction.credit ? m.amount.value : -m.amount.value;
  }
  return (
    Paise(net.abs()),
    net > 0
        ? Direction.credit
        : net < 0
        ? Direction.debit
        : Direction.unknown,
  );
}

/// The B3 card of linked payments (#112): dark gradient, corner glow, a lit
/// link tile, a small capital [tag] over the [title], then [children].
class LinkCardShell extends StatelessWidget {
  const LinkCardShell({
    super.key,
    required this.tag,
    required this.title,
    required this.semantics,
    required this.children,
  });

  final String tag;
  final String title;
  final String semantics;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: semantics,
      child: PatternSurface(
        radius: PatternTokens.radius,
        glow: true,
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const PatternIconTile(icon: Icons.link_rounded),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tag.toUpperCase(),
                          style: patternTagStyle(context),
                        ),
                        Text(
                          title,
                          maxLines: Sizes.payeeMaxLines,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.s12),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// The payments as a compact timeline: a thin rail on the left, one row each.
class LinkRail extends StatelessWidget {
  const LinkRail({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(
        left: BorderSide(
          color: context.fincyColors.line,
          width: PatternTokens.memberRule,
        ),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.only(left: Space.s4),
      child: Column(children: rows),
    ),
  );
}

/// "Net ₹1,400 received", "Net ₹100 paid" or "Settled ₹0".
String linkNetReadout(AppLocalizations l10n, Paise net, Direction direction) {
  final amount = formatRupees(net);
  return switch (direction) {
    Direction.credit => l10n.linkedNetReceived(amount),
    Direction.debit => l10n.linkedNetPaid(amount),
    Direction.unknown => l10n.linkedNetSettled(amount),
  };
}

/// The dates [members] span, in IST: `11 Nov`, `3–7 Dec` or `28 Nov – 2 Dec`.
String linkDateRange(BuildContext context, List<LedgerEntry> members) {
  final locale = Localizations.localeOf(context).languageCode;
  final from = istNow(members.first.occurredAt);
  final to = istNow(members.last.occurredAt);
  String day(DateTime d) => '${d.day} ${monthShort(d.month, locale)}';
  if (from.year == to.year && from.month == to.month) {
    return from.day == to.day ? day(from) : '${from.day}–${day(to)}';
  }
  return '${day(from)} – ${day(to)}';
}

/// "Net ₹1,400 received", "Net ₹100 paid" or "Settled ₹0", in the linked
/// colour, under a hairline.
class LinkedNetReadout extends StatelessWidget {
  const LinkedNetReadout({
    super.key,
    required this.net,
    required this.direction,
  });

  final Paise net;
  final Direction direction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.fincyColors.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: Space.s12),
        child: Text(
          linkNetReadout(l10n, net, direction),
          style: Theme.of(context).textTheme.titleMedium!.copyWith(
            color: context.fincyColors.txn.linked,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// A ghost button: text only, in a 48 dp touch target.
class LinkGhostButton extends StatelessWidget {
  const LinkGhostButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PatternTapTarget(
    label: label,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s12),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge!.copyWith(
          color: context.fincyColors.text2,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
  );
}

/// The small accent outline pill. A null [onTap] dims it.
class LinkPillButton extends StatelessWidget {
  const LinkPillButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.fincyColors.accent;
    return PatternTapTarget(
      label: label,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? .4 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: accent.withValues(alpha: PatternTokens.yesFill),
            border: Border.all(
              color: accent.withValues(alpha: PatternTokens.yesBorder),
            ),
            borderRadius: BorderRadius.circular(Radii.pill),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: PatternTokens.buttonSize,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      icon,
                      size: PatternTokens.closeIconSize,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: Space.s4),
                  Flexible(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.labelLarge!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The ghost button on the left, the pill on the right; they wrap at large
/// text.
class LinkActions extends StatelessWidget {
  const LinkActions({super.key, required this.ghost, required this.pill});

  final Widget ghost;
  final Widget pill;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s8),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.s8,
      runSpacing: Space.s8,
      children: [ghost, pill],
    ),
  );
}

/// "These look like one payment" (#105, #112): the person, each payment as a
/// timeline row with a tick, the net of the ticked ones, and Keep separate or
/// Club N. Untick a payment to leave it out of the club. Shown for the newest
/// suggestion; [moreCount] others wait behind "+N more".
class LinkSuggestionCard extends StatefulWidget {
  const LinkSuggestionCard({
    super.key,
    required this.suggestion,
    required this.onClub,
    required this.onKeepSeparate,
    this.moreCount = 0,
    this.onMore,
  });

  final LinkSuggestion suggestion;

  /// Called with the ids of the ticked payments (at least two).
  final void Function(Set<int> chosen) onClub;
  final VoidCallback onKeepSeparate;

  /// Suggestions beyond this one; "+N more" shows when above zero.
  final int moreCount;
  final VoidCallback? onMore;

  @override
  State<LinkSuggestionCard> createState() => _LinkSuggestionCardState();
}

class _LinkSuggestionCardState extends State<LinkSuggestionCard> {
  late Set<int> _chosen = _allIds();

  Set<int> _allIds() => {for (final m in widget.suggestion.members) m.id};

  @override
  void didUpdateWidget(LinkSuggestionCard old) {
    super.didUpdateWidget(old);
    final all = _allIds();
    // A new set of payments (another group, or one that grew) starts ticked.
    if (all.length != _chosen.length ||
        !all.containsAll(old.suggestion.members.map((m) => m.id))) {
      _chosen = all;
    }
  }

  void _toggle(int id) => setState(() {
    _chosen = _chosen.contains(id)
        ? ({..._chosen}..remove(id))
        : {..._chosen, id};
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final s = widget.suggestion;
    final ticked = [
      for (final m in s.members)
        if (_chosen.contains(m.id)) m,
    ];
    final (net, direction) = linkNet(ticked);
    final canClub = ticked.length >= linkMinChosen;
    return LinkCardShell(
      tag: l10n.linkedTagSuggested(s.members.length, linkSpanDays(s.members)),
      title: s.counterparty,
      semantics: l10n.linkedCardSemantics(s.counterparty, s.members.length),
      children: [
        LinkRail(
          rows: [
            for (final m in s.members)
              _MemberRow(
                key: ValueKey('link-member-${m.id}'),
                entry: m,
                ticked: _chosen.contains(m.id),
                onToggle: () => _toggle(m.id),
              ),
          ],
        ),
        const SizedBox(height: Space.s12),
        LinkedNetReadout(net: net, direction: direction),
        if (!canClub)
          Padding(
            padding: const EdgeInsets.only(top: Space.s4),
            child: Text(
              l10n.linkedPickTwo,
              style: text.bodySmall!.copyWith(color: colors.text3),
            ),
          ),
        LinkActions(
          ghost: LinkGhostButton(
            key: const ValueKey('link-keep'),
            label: l10n.linkedKeepSeparate,
            onTap: widget.onKeepSeparate,
          ),
          pill: LinkPillButton(
            key: const ValueKey('link-club'),
            label: l10n.linkedClubCount(ticked.length),
            icon: Icons.link_rounded,
            onTap: canClub ? () => widget.onClub({..._chosen}) : null,
          ),
        ),
        if (widget.moreCount > 0)
          FincyButton(
            key: const ValueKey('link-more'),
            label: l10n.linkedMore(widget.moreCount),
            kind: FincyButtonKind.text,
            onPressed: widget.onMore,
          ),
      ],
    );
  }
}

/// A payment may only be clubbed with at least one other.
const linkMinChosen = 2;

/// One timeline row: a tick that toggles, and the date and signed amount that
/// open the payment (#130). An unticked
/// payment is dimmed: it counts on its own.
class _MemberRow extends StatelessWidget {
  const _MemberRow({
    super.key,
    required this.entry,
    required this.ticked,
    required this.onToggle,
  });

  final LedgerEntry entry;
  final bool ticked;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Space.minTarget),
      child: Row(
        children: [
          Semantics(
            label: AppLocalizations.of(context).linkedTickSemantics,
            child: Checkbox(
              key: ValueKey('link-check-${entry.id}'),
              value: ticked,
              onChanged: (_) => onToggle(),
              activeColor: colors.accent,
              checkColor: colors.onAccent,
              side: BorderSide(
                color: colors.text3,
                width: PatternTokens.memberCheckBorder,
              ),
            ),
          ),
          Expanded(
            child: OpenPaymentBody(
              id: entry.id,
              label: formatIstDate(entry.occurredAt),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Space.minTarget),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatIstDate(entry.occurredAt),
                        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                          color: ticked ? colors.text : colors.text3,
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    AmountText(
                      entry.amount,
                      size: AmountSize.small,
                      color: ticked ? null : colors.text3,
                      sign: entry.direction == Direction.credit
                          ? AmountSign.income
                          : AmountSign.spend,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A group's net as an amount in the linked colour: signed by its direction,
/// or "Settled · ₹0" when the payments cancel out (#105). The anchor row of a
/// clubbed group shows it.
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

/// A suggestion as a collapsed stack of cards (#116): the link tile, "Linked?
/// · dates", the person, the net with "net of N", one chip per payment and a
/// chevron, with two thinner card edges peeking below. The whole card opens
/// the group's page.
class LinkDeckCard extends StatelessWidget {
  const LinkDeckCard({super.key, required this.suggestion});

  final LinkSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final s = suggestion;
    return _LinkTap(
      suggestion: s,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PatternSurface(
            radius: PatternTokens.radius,
            child: Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      PatternIconTile(
                        icon: Icons.link_rounded,
                        color: colors.txn.linked,
                      ),
                      const SizedBox(width: Space.s12),
                      Expanded(
                        flex: PatternTokens.deckNameFlex,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n
                                  .linkedDeckEyebrow(
                                    linkDateRange(context, s.members),
                                  )
                                  .toUpperCase(),
                              maxLines: PatternTokens.deckEyebrowLines,
                              overflow: TextOverflow.ellipsis,
                              style: patternTagStyle(context),
                            ),
                            Text(
                              s.counterparty,
                              maxLines: Sizes.payeeMaxLines,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleMedium!.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: Space.s8),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            LinkedNetAmount(
                              net: s.net,
                              direction: s.netDirection,
                            ),
                            Text(
                              l10n.linkedDeckNetOf(s.members.length),
                              style: text.labelSmall!.copyWith(
                                color: colors.text3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: colors.text3),
                    ],
                  ),
                  const SizedBox(height: Space.s12),
                  Wrap(
                    spacing: Space.s8,
                    runSpacing: Space.s8,
                    children: [
                      for (final m in s.members) _PaymentChip(entry: m),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const DeckEdges(),
        ],
      ),
    );
  }
}

/// One tap target around a deck card: a button for a screen reader, labelled
/// with the person and the net, that opens the group's page.
class _LinkTap extends StatelessWidget {
  const _LinkTap({required this.suggestion, required this.child});

  final LinkSuggestion suggestion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final s = suggestion;
    void open() => context.push(Routes.linkedGroupOf(s.id));
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: AmountMask.of(context)
          ? l10n.linkedDeckSemanticsMasked(s.counterparty, s.members.length)
          : l10n.linkedDeckSemantics(
              s.counterparty,
              s.members.length,
              linkNetReadout(l10n, s.net, s.netDirection),
            ),
      onTap: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: child,
      ),
    );
  }
}

/// One payment of a deck card: received in teal with a plus, paid in plain
/// text with a minus.
class _PaymentChip extends StatelessWidget {
  const _PaymentChip({required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final received = entry.direction == Direction.credit;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: colors.line),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s8,
          vertical: Space.s4,
        ),
        child: Text(
          formatRupees(
            entry.amount,
            sign: received ? AmountSign.income : AmountSign.spend,
          ),
          style: Theme.of(context).textTheme.labelMedium!.copyWith(
            color: received ? colors.txn.received : colors.text2,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// The two thin card edges peeking below a deck card, each narrower than the
/// one above. Shared by the big and the small deck card.
class DeckEdges extends StatelessWidget {
  const DeckEdges({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _DeckEdge(key: ValueKey('deck-edge-0'), inset: Space.s8),
      _DeckEdge(key: ValueKey('deck-edge-1'), inset: Space.s16),
    ],
  );
}

/// A thin card edge under a deck card, narrower by [inset] each side.
class _DeckEdge extends StatelessWidget {
  const _DeckEdge({super.key, required this.inset});

  final double inset;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    // Lighter than the page and with a visible rim, so the stack reads at a
    // glance on the near-black background.
    final line = BorderSide(color: colors.glassLine);
    const bottom = Radius.circular(Radii.small);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(left: line, right: line, bottom: line),
          borderRadius: const BorderRadius.only(
            bottomLeft: bottom,
            bottomRight: bottom,
          ),
        ),
        child: const SizedBox(height: PatternTokens.deckEdgeHeight),
      ),
    );
  }
}

/// "Linked payments?" with "See all N", then a sideways-swiping row of small
/// deck cards, one per suggestion (#118); nothing at all while there is none.
class LinkSuggestionSection extends ConsumerWidget {
  const LinkSuggestionSection({super.key, this.padding = EdgeInsets.zero});

  /// Space around the section, only while it shows.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(linkSuggestionsProvider);
    // Loading with nothing known yet: the row stays as it is.
    return Reveal(
      loading: async.isLoading && !async.hasValue,
      child: _section(context, ref),
    );
  }

  /// The section, or null while there is nothing to show ([Reveal] opens
  /// and closes it).
  Widget? _section(BuildContext context, WidgetRef ref) {
    final all = ref.watch(linkSuggestionsProvider).value;
    if (all == null || all.isEmpty) return null;
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: padding,
      // Full width inside the left-aligned columns of Home and Insights.
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.linkedSectionTitle,
                      style: text.titleSmall!.copyWith(color: colors.text2),
                    ),
                  ),
                ),
                // Wraps under the title instead of overflowing on large text.
                Flexible(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const LinkedReviewButton(),
                      PatternTapTarget(
                        key: const ValueKey('link-see-all'),
                        label: l10n.linkedSeeAll(all.length),
                        onTap: () => context.push(Routes.linked),
                        child: Text(
                          l10n.linkedSeeAll(all.length),
                          style: text.labelLarge!.copyWith(
                            color: colors.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            // Cards grow with the text: the row is as tall as the tallest.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final s in all) ...[
                      _MiniDeckCard(key: ValueKey('link-mini-${s.id}'), s: s),
                      const SizedBox(width: Space.s12),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Review": opens the swipe review of the suggestions (#127). A small accent
/// label with a cards icon in a 48 dp target; show it only while there are
/// suggestions.
class LinkedReviewButton extends StatelessWidget {
  const LinkedReviewButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return PatternTapTarget(
      key: const ValueKey('link-review'),
      label: l10n.linkedReviewButtonSemantics,
      onTap: () => context.push(Routes.linkedReview),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.style_outlined,
            size: PatternTokens.memberCloseIconSize,
            color: colors.accent,
          ),
          const SizedBox(width: Space.s4),
          Flexible(
            child: Text(
              l10n.linkedReviewButton,
              style: Theme.of(context).textTheme.labelLarge!.copyWith(
                color: colors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small deck card of the Home row: dates and count, the person, the net.
class _MiniDeckCard extends StatelessWidget {
  const _MiniDeckCard({super.key, required this.s});

  final LinkSuggestion s;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return _LinkTap(
      suggestion: s,
      child: SizedBox(
        width: PatternTokens.miniDeckWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: PatternSurface(
                radius: Radii.card,
                child: Padding(
                  padding: const EdgeInsets.all(Space.s12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n
                            .linkedMiniEyebrow(
                              linkDateRange(context, s.members),
                              s.members.length,
                            )
                            .toUpperCase(),
                        maxLines: PatternTokens.deckEyebrowLines,
                        overflow: TextOverflow.ellipsis,
                        style: patternTagStyle(context),
                      ),
                      Text(
                        s.counterparty,
                        maxLines: Sizes.payeeMaxLines,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: Space.s8),
                      LinkedNetAmount(
                        net: s.net,
                        direction: s.netDirection,
                        alignment: AlignmentDirectional.centerStart,
                      ),
                      Text(
                        l10n.linkedNetCaption,
                        style: text.labelSmall!.copyWith(
                          color: context.fincyColors.text3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const DeckEdges(),
          ],
        ),
      ),
    );
  }
}
