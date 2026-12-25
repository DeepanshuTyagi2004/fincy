import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../shell/fincy_snack.dart';
import '../../widgets/reveal.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_check.dart';
import '../../widgets/day_heading.dart';
import '../transaction/txn_tile.dart';
import 'link_suggestion_card.dart';
import 'open_payment_body.dart';

/// Sizes of the group page that no shared token covers (design K2, #118).
abstract final class _GroupTokens {
  static const double dimmed = .45;
  static const double strike = 1;

  /// Above this text scale the review bar stacks its two buttons.
  static const double stackTextScale = 1.5;
  static const int ghostFlex = 2;
  static const int primaryFlex = 3;
}

/// `5 Dec`, or `5 Dec 2025` when the IST date [d] is not in [thisYear].
String _linkedDay(DateTime d, String locale, int thisYear) {
  final day = '${d.day} ${monthShort(d.month, locale)}';
  return d.year == thisYear ? day : '$day ${d.year}';
}

/// The IST dates the payments span: `5 Dec`, `3–7 Dec` or `28 Nov – 2 Dec`,
/// with the year when it is not [thisYear]. [members] run oldest first.
String linkedDateRange(
  List<LedgerEntry> members,
  String locale, {
  required int thisYear,
}) {
  final a = istNow(members.first.occurredAt);
  final b = istNow(members.last.occurredAt);
  if (a.year != b.year) {
    // Both ends say their year: no year is taken as read.
    return '${_linkedDay(a, locale, 0)} – ${_linkedDay(b, locale, 0)}';
  }
  final end = _linkedDay(b, locale, thisYear);
  if (a.month != b.month) {
    return '${a.day} ${monthShort(a.month, locale)} – $end';
  }
  return a.day == b.day ? end : '${a.day}–$end';
}

/// What came in and what went out across [entries], each as a positive amount.
(Paise, Paise) linkTotals(Iterable<LedgerEntry> entries) {
  var received = 0;
  var paid = 0;
  for (final e in entries) {
    if (e.direction == Direction.credit) {
      received += e.amount.value;
    } else {
      paid += e.amount.value;
    }
  }
  return (Paise(received), Paise(paid));
}

/// Where a payment came from: added by hand, a UPI payment, else the channel
/// that carried it (email, notification, or a bank text message).
String linkedSourceLabel(AppLocalizations l10n, LedgerEntry e) {
  if (e.isManual) return l10n.linkedSourceManual;
  if (e.method == PaymentMethod.upi) return l10n.linkedSourceUpi;
  if (e.channels.contains(Channel.email)) return l10n.linkedSourceEmail;
  if (e.channels.contains(Channel.notification)) {
    return l10n.linkedSourceNotification;
  }
  // The same order as `sourceLabel`: a text message beside a statement row
  // is a bank text message.
  if (e.channels.contains(Channel.statement) &&
      !e.channels.contains(Channel.sms)) {
    return l10n.linkedSourceStatement;
  }
  return l10n.linkedSourceSms;
}

/// The person, the net large and a caption under it.
class LinkedHero extends StatelessWidget {
  const LinkedHero({
    super.key,
    required this.counterparty,
    required this.net,
    required this.direction,
    required this.caption,
    this.showNet = true,
  });

  final String counterparty;
  final Paise net;
  final Direction direction;
  final String caption;

  /// False when no payment counts, so there is no net to state.
  final bool showNet;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ExcludeSemantics(child: FincyAppTile.initial(counterparty)),
            const SizedBox(width: Space.s12),
            Expanded(child: Text(counterparty, style: text.titleMedium)),
          ],
        ),
        Reveal(
          child: showNet
              ? Padding(
                  padding: const EdgeInsets.only(top: Space.s24),
                  child: LinkedNetAmount(
                    key: const ValueKey('linked-hero-net'),
                    net: net,
                    direction: direction,
                    size: AmountSize.hero,
                    alignment: AlignmentDirectional.centerStart,
                  ),
                )
              : null,
        ),
        const SizedBox(height: Space.s4),
        Text(
          caption,
          key: const ValueKey('linked-hero-caption'),
          maxLines: Sizes.payeeMaxLines,
          overflow: TextOverflow.ellipsis,
          style: text.bodyMedium!.copyWith(color: colors.soft),
        ),
      ],
    );
  }
}

/// The Received and Paid cells.
class LinkedTotals extends StatelessWidget {
  const LinkedTotals({super.key, required this.received, required this.paid});

  final Paise received;
  final Paise paid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _Cell(
            label: l10n.linkedTotalReceived,
            amount: received,
            color: colors.text,
            valueKey: const ValueKey('linked-total-received'),
          ),
        ),
        const SizedBox(width: Space.s12),
        Expanded(
          child: _Cell(
            label: l10n.linkedTotalPaid,
            amount: paid,
            color: colors.text,
            valueKey: const ValueKey('linked-total-paid'),
          ),
        ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.label,
    required this.amount,
    required this.color,
    required this.valueKey,
  });

  final String label;
  final Paise amount;
  final Color color;
  final Key valueKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall!.copyWith(color: context.fincyColors.soft),
        ),
        const SizedBox(height: Space.s4),
        AmountText(
          amount,
          key: valueKey,
          size: AmountSize.small,
          color: color,
          alignment: AlignmentDirectional.centerStart,
        ),
      ],
    ),
  );
}

/// One payment of a group: [title], the day and time with a small source tag,
/// and the amount.
///
/// The body of the row always opens the payment (#130). With [ticked] set it
/// is a suggestion row: a checkbox (48 dp) beside the body toggles through
/// [onToggle]; an unticked row is dimmed and its amount struck through.
class LinkedPaymentRow extends ConsumerWidget {
  const LinkedPaymentRow({
    super.key,
    required this.entry,
    required this.title,
    this.onToggle,
    this.ticked,
    this.tiled = false,
  });

  /// The payee's tile before the row.
  final bool tiled;

  final LedgerEntry entry;
  final String title;
  final VoidCallback? onToggle;
  final bool? ticked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final on = ticked ?? true;
    final ist = istNow(entry.occurredAt);
    final locale = l10n.localeName;
    final when = l10n.linkedPaymentWhen(
      dayLabel(l10n, locale, ist, now: ref.watch(nowProvider)),
      formatIstTime(entry.occurredAt),
    );
    final amount = AmountText(
      entry.amount,
      size: AmountSize.small,
      color: on ? null : colors.text3,
      sign: entry.direction == Direction.credit
          ? AmountSign.income
          : AmountSign.spend,
    );
    final shown = on
        ? amount
        : Stack(
            key: ValueKey('linked-strike-${entry.id}'),
            alignment: Alignment.center,
            children: [
              amount,
              Positioned.fill(
                child: Center(
                  child: SizedBox(
                    height: _GroupTokens.strike,
                    child: ColoredBox(color: colors.text3),
                  ),
                ),
              ),
            ],
          );
    // At large text the amount goes under the words, shrunk if it must.
    final stacked = stackButtons(context);
    final body = Row(
      children: [
        if (tiled) ...[
          ExcludeSemantics(child: TxnTile(entry: entry, asPayee: true)),
          const SizedBox(width: Space.s12),
        ],
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: text.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w500,
                    color: on ? colors.text : colors.text3,
                  ),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Space.s8,
                  children: [
                    Text(
                      when,
                      style: text.bodySmall!.copyWith(color: colors.text3),
                    ),
                    Text(
                      linkedSourceLabel(l10n, entry),
                      style: text.bodySmall!.copyWith(color: colors.soft),
                    ),
                  ],
                ),
                if (stacked) FittedBox(fit: BoxFit.scaleDown, child: shown),
              ],
            ),
          ),
        ),
        if (!stacked) ...[const SizedBox(width: Space.s12), shown],
      ],
    );
    final card = Opacity(
      opacity: on ? 1 : _GroupTokens.dimmed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.minTarget),
        child: Row(
          children: [
            if (ticked case final value?)
              FincyCheck(
                key: ValueKey('linked-check-${entry.id}'),
                value: value,
                label: l10n.linkedTickSemantics,
                onChanged: (_) => onToggle?.call(),
              ),
            Expanded(
              child: OpenPaymentBody(
                id: entry.id,
                label: '$title, $when',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Space.minTarget),
                  child: body,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return card;
  }
}

/// The filled button of the bottom bar. A null [onTap] dims it.
class LinkedSilverButton extends StatelessWidget {
  const LinkedSilverButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      FincyButton(label: label, onPressed: onTap);
}

/// The outlined button beside the filled one. A null [onTap] dims it.
class LinkedOutlineButton extends StatelessWidget {
  const LinkedOutlineButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => FincyButton(
    label: label,
    kind: FincyButtonKind.secondary,
    onPressed: onTap,
  );
}

/// The buttons under the page, over the screen's bottom inset. [ghost] and
/// [primary] sit side by side; large text puts the primary over the ghost, so
/// neither label wraps letter by letter. [stacked] does that at every size.
class LinkedBottomBar extends StatelessWidget {
  const LinkedBottomBar({
    super.key,
    required this.ghost,
    required this.primary,
    this.stacked = false,
  });

  final bool stacked;

  final Widget ghost;
  final Widget primary;

  @override
  Widget build(BuildContext context) => FincyBottomBar(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        Space.screen,
        Space.s12,
        Space.screen,
        Space.s12 + MediaQuery.paddingOf(context).bottom,
      ),
      child:
          stacked ||
              MediaQuery.textScalerOf(context).scale(1) >
                  _GroupTokens.stackTextScale
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                primary,
                const SizedBox(height: Space.s8),
                ghost,
              ],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: _GroupTokens.ghostFlex, child: ghost),
                  const SizedBox(width: Space.s12),
                  Expanded(flex: _GroupTokens.primaryFlex, child: primary),
                ],
              ),
            ),
    ),
  );
}
