import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/merchant_logo.dart' show FullLogo;
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_card.dart';
import '../linked/link_suggestion_card.dart';
import 'entry_display.dart';
import 'income_guess.dart';
import 'swipe_to_split.dart';
import 'txn_tile.dart';

/// One transaction as a list row, colour coded by type (#101): a tile (logo,
/// initial on a brand or neutral colour, or a type icon), the payee, the type
/// label in the type's colour with the time or date, and the amount in the
/// type's colour. Home Recent, the transactions list and its search results
/// all use it. A tap opens the detail, growing it out of the tapped row.
/// [now] (UTC) decides whether the row shows a time (today) or a date.
///
/// A clubbed group shows as one linked row with its net, opening the group
/// page; a payment Fincy suggests clubbing carries a "Linked?" chip (#105).
class TransactionRow extends StatelessWidget {
  const TransactionRow({
    super.key,
    required this.entry,
    required this.now,
    this.bundledLogos,
    this.fullLogos,
    this.linkedCount,
    this.swipeToSplit = true,
  });

  final LedgerEntry entry;
  final DateTime now;

  /// Merchants with a bundled logo, when a test supplies its own.
  final Set<String>? bundledLogos;

  /// Merchants with an original full-colour logo, when a test supplies its own.
  final Map<String, FullLogo>? fullLogos;

  /// How many payments the entry's clubbed group holds (`linkedCounts`).
  final int? linkedCount;

  /// Whether a leftward swipe splits the payment. False inside a horizontal
  /// pager (the Calendar months), where the swipe belongs to the pager.
  final bool swipeToSplit;

  /// The spoken label. A received payment keeps its direction: its row word is
  /// an income category ("Salary" alone would not say it was money in). A
  /// split payment adds "of ₹Y", the whole payment its share is part of.
  String _spoken(
    AppLocalizations l10n,
    String payee,
    String type,
    String when,
  ) {
    final base = entry.txnKind == TxnKind.received
        ? l10n.txnRowSemanticsReceived(payee, type, when)
        : l10n.txnRowSemantics(payee, type, when);
    return entry.myShare == null && entry.settledPaise == null
        ? base
        : '$base, ${l10n.txnRowOfPaid(formatRupees(entry.paidAmount))}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final kind = entry.txnKind;
    final tone = txnKindColor(colors.txn, kind);
    final today = formatIstDate(entry.occurredAt) == formatIstDate(now);
    final when = today
        ? formatIstTime(entry.occurredAt)
        : formatIstDate(entry.occurredAt);
    final payee = entry.payeeLabelText(l10n);
    final guess = entry.incomeGuess;
    final type = entry.typeLabel(l10n, linkedCount: linkedCount);
    final amount = kind == TxnKind.linked
        ? LinkedNetAmount(net: entry.amount, direction: entry.direction)
        : AmountText(
            entry.amount,
            size: AmountSize.medium,
            color: tone,
            sign: kind == TxnKind.spend
                ? AmountSign.spend
                : kind == TxnKind.received
                ? AmountSign.income
                : AmountSign.none,
            prefix: kind == TxnKind.selfTransfer ? transferArrow : '',
          );

    // A split or a settle-up leaves less than was paid: say what was paid.
    final partOfPayment = entry.myShare != null || entry.settledPaise != null;
    return SwipeToSplit(
      enabled: swipeToSplit && canSwipeToSplit(entry),
      onSplit: () => startSplit(context, entry),
      verticalInset: Space.s4,
      child: Semantics(
        container: true,
        button: true,
        customSemanticsActions: swipeToSplit
            ? splitSemanticsActions(context, entry)
            : null,
        label: _spoken(
          l10n,
          payee,
          entry.showsUnsure ? '$type, ${l10n.txnRowUnsure}' : type,
          when,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () {
              if (kind == TxnKind.linked) {
                context.push(Routes.linkedGroupOf(entry.groupId!));
                return;
              }
              final box = context.findRenderObject()! as RenderBox;
              context.push(
                Routes.txn(entry.id),
                extra: box.localToGlobal(Offset.zero) & box.size,
              );
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: TxnTokens.rowMinHeight,
              ),
              child: LayoutBuilder(
                builder: (context, box) => Row(
                  children: [
                    ExcludeSemantics(
                      child: TxnTile(
                        entry: entry,
                        bundledLogos: bundledLogos,
                        fullLogos: fullLogos,
                      ),
                    ),
                    const SizedBox(width: TxnTokens.tileGap),
                    Expanded(
                      child: ExcludeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              payee,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleMedium,
                            ),
                            const SizedBox(height: Space.s4),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: type,
                                    style: TextStyle(
                                      // A guess is not confirmed: muted.
                                      color: guess == null
                                          ? tone
                                          : colors.text2,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  TextSpan(text: ' ${l10n.txnRowWhen(when)}'),
                                  // The same rows the Home "unsure" count
                                  // opens (#121).
                                  if (entry.settledPaise != null)
                                    TextSpan(
                                      text:
                                          ' · ${l10n.txnSettleUp(formatRupees(entry.settledPaise!))}',
                                      style: TextStyle(
                                        color: colors.accent,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  if (entry.showsUnsure)
                                    TextSpan(
                                      text: ' · ${l10n.txnRowUnsure}',
                                      style: TextStyle(
                                        color: colors.needsReview,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall!.copyWith(
                                color: colors.text2,
                              ),
                            ),
                            if (entry.groupStatus == GroupStatus.suggested) ...[
                              const SizedBox(height: Space.s4),
                              _LinkedChip(groupId: entry.groupId!),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (guess != null) GuessConfirmButton(entry: entry),
                    const SizedBox(width: Space.s12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                      ),
                      child: !partOfPayment
                          ? amount
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                amount,
                                ExcludeSemantics(
                                  child: _OfPaid(
                                    paid: entry.paidAmount,
                                    icon: entry.myShare != null
                                        ? Icons.call_split_rounded
                                        : Icons.link_rounded,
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
      ),
    );
  }
}

/// "of ₹5,000" under the share on a split payment (the split glyph) or the
/// kept part of a settled one (the link glyph).
class _OfPaid extends StatelessWidget {
  const _OfPaid({required this.paid, required this.icon});

  final Paise paid;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final style = Theme.of(
      context,
    ).textTheme.bodySmall!.copyWith(color: colors.text2);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Icon(icon, size: Sizes.pillIcon, color: colors.text2),
        ),
        const SizedBox(width: Space.s4),
        Flexible(
          child: Text(
            AppLocalizations.of(context).txnRowOfPaid(formatRupees(paid)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}

/// The small "Linked?" chip on a payment that may belong to a group; a tap
/// opens the group to answer (#105).
class _LinkedChip extends StatelessWidget {
  const _LinkedChip({required this.groupId});

  final int groupId;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: FincyCard(
        key: const ValueKey('linked-chip'),
        radius: Radii.pill,
        onTap: () => context.push(Routes.linkedGroupOf(groupId)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Sizes.pillHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.link_rounded,
                    size: Sizes.pillIcon,
                    color: colors.txn.linked,
                  ),
                ),
                const SizedBox(width: Space.s4),
                Flexible(
                  child: Text(
                    AppLocalizations.of(context).linkedChip,
                    style: Theme.of(
                      context,
                    ).textTheme.labelMedium!.copyWith(color: colors.txn.linked),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
