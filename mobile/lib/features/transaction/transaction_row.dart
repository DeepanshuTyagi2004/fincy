import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/merchant_logo.dart' show FullLogo;
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart' show stackButtons;
import '../../widgets/fincy_chip.dart';
import '../../widgets/list_row.dart';
import '../linked/link_suggestion_card.dart';
import 'entry_display.dart';
import 'income_guess.dart';
import 'swipe_to_split.dart';
import 'txn_tile.dart';

/// One transaction as a list row (#101): an app tile (logo, initial or a type
/// icon), the payee, what it is with the time or date, and the amount.
/// Home Recent, the transactions list and its search results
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
    this.underDay = false,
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

  /// The row sits under a heading that names its day, so it shows the time.
  final bool underDay;

  /// The spoken label. A received payment keeps its direction: its row word is
  /// an income category ("Salary" alone would not say it was money in). A
  /// split payment adds "of ₹Y", the whole payment its share is part of.
  String _spoken(
    AppLocalizations l10n,
    String payee,
    String type,
    String when, {
    required bool masked,
  }) {
    final base = entry.txnKind == TxnKind.received
        ? l10n.txnRowSemanticsReceived(payee, type, when)
        : l10n.txnRowSemantics(payee, type, when);
    return entry.myShare == null && entry.settledPaise == null
        ? base
        : '$base, ${l10n.txnRowOfPaid(_money(entry.paidAmount, masked))}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final kind = entry.txnKind;
    final masked = AmountMask.of(context);
    final today =
        underDay || formatIstDate(entry.occurredAt) == formatIstDate(now);
    final when = today
        ? formatIstTime(entry.occurredAt)
        : formatIstShortDate(entry.occurredAt, now: now);
    final payee = entry.payeeLabelText(l10n);
    final guess = entry.incomeGuess;
    final type = entry.typeLabel(l10n, linkedCount: linkedCount);
    // Money that only moved is soft: it is in no total.
    final moved = kind == TxnKind.selfTransfer || kind == TxnKind.cardBill;
    final amount = kind == TxnKind.linked
        ? LinkedNetAmount(net: entry.amount, direction: entry.direction)
        : AmountText(
            entry.amount,
            color: moved ? colors.soft : null,
            sign: kind == TxnKind.spend
                ? AmountSign.spend
                : kind == TxnKind.received
                ? AmountSign.income
                : AmountSign.none,
          );
    // At large text the amount goes under the words, so the name keeps the
    // row's width (#261).
    final stacked = stackButtons(context);
    // A split or a settle-up leaves less than was paid: say what was paid.
    final partOfPayment = entry.myShare != null || entry.settledPaise != null;
    final subtitle = [
      '$type ${l10n.txnRowWhen(when)}',
      if (entry.settledPaise != null)
        l10n.txnSettleUp(_money(entry.settledPaise!, masked)),
      // The same rows the Home "unsure" count opens (#121).
      if (entry.showsUnsure) l10n.txnRowUnsure,
    ].join(' · ');

    final figures = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Under the name the amount comes first, in line with it.
        if (guess != null && !stacked) GuessConfirmButton(entry: entry),
        Flexible(
          child: !partOfPayment
              ? amount
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: stacked
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.end,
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
        if (guess != null && stacked) GuessConfirmButton(entry: entry),
      ],
    );
    final chip = entry.groupStatus == GroupStatus.suggested
        ? Padding(
            padding: const EdgeInsets.only(top: Space.s4),
            child: _LinkedChip(groupId: entry.groupId!),
          )
        : null;

    return SwipeToSplit(
      enabled: swipeToSplit && canSwipeToSplit(entry),
      onSplit: () => startSplit(context, entry),
      verticalInset: Space.s4,
      child: ListRow(
        title: payee,
        subtitle: subtitle,
        leading: TxnTile(
          entry: entry,
          bundledLogos: bundledLogos,
          fullLogos: fullLogos,
        ),
        keepChildSemantics: true,
        semanticsLabel: _spoken(
          l10n,
          payee,
          entry.showsUnsure ? '$type, ${l10n.txnRowUnsure}' : type,
          when,
          masked: masked,
        ),
        customSemanticsActions: swipeToSplit
            ? splitSemanticsActions(context, entry)
            : null,
        footer: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [figures, ?chip],
              )
            : chip,
        trailing: stacked ? null : figures,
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
      ),
    );
  }
}

String _money(Paise amount, bool masked) =>
    masked ? maskedAmount : formatRupees(amount);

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
            AppLocalizations.of(
              context,
            ).txnRowOfPaid(_money(paid, AmountMask.of(context))),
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
  Widget build(BuildContext context) => FincyChip(
    key: const ValueKey('linked-chip'),
    label: AppLocalizations.of(context).linkedChip,
    icon: Icons.link_rounded,
    onTap: () => context.push(Routes.linkedGroupOf(groupId)),
  );
}
