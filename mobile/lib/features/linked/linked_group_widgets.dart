import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../shell/fincy_snack.dart';
import '../../widgets/amount_text.dart';
import 'link_suggestion_card.dart';
import 'open_payment_body.dart';

/// Sizes of the group page that no shared token covers (design K2, #118).
abstract final class _GroupTokens {
  static const double avatar = 56;
  static const double ringWidth = 1.5;
  static const double ringFill = .10;
  static const double dimmed = .45;
  static const double strike = 1;
  static const double tagRadius = 5;

  /// Above this text scale the review bar stacks its two buttons.
  static const double stackTextScale = 1.5;
  static const int ghostFlex = 2;
  static const int primaryFlex = 3;
}

/// Up to two initials of [name], in capitals.
String linkedInitials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .take(2)
    .map((w) => String.fromCharCode(w.runes.first))
    .join()
    .toUpperCase();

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

/// The person in a silver-ringed avatar, the net large in the linked colour
/// and a caption under it.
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
    final linked = colors.txn.linked;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: Space.s8),
      child: Column(
        children: [
          ExcludeSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: linked.withValues(alpha: _GroupTokens.ringFill),
                border: Border.all(
                  color: linked,
                  width: _GroupTokens.ringWidth,
                ),
              ),
              child: SizedBox.square(
                dimension: _GroupTokens.avatar,
                child: Center(
                  child: Text(
                    linkedInitials(counterparty),
                    style: text.titleMedium!.copyWith(
                      color: linked,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.s8),
          Text(
            counterparty,
            textAlign: TextAlign.center,
            style: text.titleMedium!.copyWith(fontWeight: FontWeight.w600),
          ),
          if (showNet) ...[
            const SizedBox(height: Space.s8),
            LinkedNetAmount(
              key: const ValueKey('linked-hero-net'),
              net: net,
              direction: direction,
              size: AmountSize.large,
              alignment: Alignment.center,
            ),
          ],
          const SizedBox(height: Space.s4),
          Text(
            caption,
            key: const ValueKey('linked-hero-caption'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: text.bodySmall!.copyWith(color: colors.text3),
          ),
        ],
      ),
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.line),
        borderRadius: BorderRadius.circular(Radii.tile),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _Cell(
                label: l10n.linkedTotalReceived,
                amount: received,
                color: colors.income,
                valueKey: const ValueKey('linked-total-received'),
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: colors.line),
            Expanded(
              child: _Cell(
                label: l10n.linkedTotalPaid,
                amount: paid,
                color: colors.text,
                valueKey: const ValueKey('linked-total-paid'),
              ),
            ),
          ],
        ),
      ),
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
    padding: const EdgeInsets.symmetric(
      horizontal: Space.s16,
      vertical: Space.s12,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: Theme.of(
            context,
          ).textTheme.labelSmall!.copyWith(color: context.fincyColors.text3),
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
/// [trailing] sits after the row (a clubbed group's remove button).
class LinkedPaymentRow extends ConsumerWidget {
  const LinkedPaymentRow({
    super.key,
    required this.entry,
    required this.title,
    this.onToggle,
    this.ticked,
    this.trailing,
  });

  final LedgerEntry entry;
  final String title;
  final VoidCallback? onToggle;
  final bool? ticked;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final on = ticked ?? true;
    final ist = istNow(entry.occurredAt);
    final locale = l10n.localeName;
    final thisYear = istNow(ref.watch(nowProvider)).year;
    final when = l10n.linkedPaymentWhen(
      '${weekdayName(ist.weekday, locale)} '
      '${_linkedDay(ist, locale, thisYear)}',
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
    final body = Row(
      children: [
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
                    _SourceTag(label: linkedSourceLabel(l10n, entry)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: Space.s12),
        if (on)
          amount
        else
          Stack(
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
          ),
        const SizedBox(width: Space.s12),
      ],
    );
    final card = Opacity(
      opacity: on ? 1 : _GroupTokens.dimmed,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.card),
          side: BorderSide(color: colors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Row(
            children: [
              if (ticked case final value?)
                Semantics(
                  label: l10n.linkedTickSemantics,
                  child: Checkbox(
                    key: ValueKey('linked-check-${entry.id}'),
                    value: value,
                    onChanged: (_) => onToggle?.call(),
                    activeColor: colors.txn.linked,
                    checkColor: colors.ink,
                    side: BorderSide(
                      color: colors.text3,
                      width: PatternTokens.memberCheckBorder,
                    ),
                  ),
                ),
              Expanded(
                child: OpenPaymentBody(
                  id: entry.id,
                  label: '$title, $when',
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: Space.minTarget,
                    ),
                    child: Row(
                      children: [
                        if (ticked == null) const SizedBox(width: Space.s12),
                        Expanded(child: body),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return trailing == null
        ? card
        : Row(
            children: [
              Expanded(child: card),
              trailing!,
            ],
          );
  }
}

class _SourceTag extends StatelessWidget {
  const _SourceTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: colors.line),
        borderRadius: BorderRadius.circular(_GroupTokens.tagRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s4),
        child: Text(
          label.toUpperCase(),
          style: Theme.of(
            context,
          ).textTheme.labelSmall!.copyWith(color: colors.text3),
        ),
      ),
    );
  }
}

/// The review buttons (#129) shrink a long label a little instead of wrapping
/// it, so a large text size keeps the bar short.
Widget _fit(bool on, Widget label) =>
    on ? FittedBox(fit: BoxFit.scaleDown, child: label) : label;

/// The filled silver pill of the bottom bar. A null [onTap] dims it.
class LinkedSilverButton extends StatelessWidget {
  const LinkedSilverButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.lit = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  /// The review screen's look (#129): a soft vertical gradient and an accent
  /// glow behind the pill.
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final fill = colors.txn.linked;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? Opacities.disabled : 1,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            color: lit ? null : fill,
            gradient: lit
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [fill, Color.lerp(fill, colors.ink, .15)!],
                  )
                : null,
            shadows: [
              if (lit && onTap != null)
                BoxShadow(
                  color: colors.accent.withValues(
                    alpha: PatternTokens.actionGlowAlpha,
                  ),
                  blurRadius: PatternTokens.actionGlowBlur,
                ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Space.minTarget),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.s16,
                      vertical: Space.s8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icon != null) ...[
                          Icon(
                            icon,
                            size: PatternTokens.closeIconSize,
                            color: colors.ink,
                          ),
                          const SizedBox(width: Space.s4),
                        ],
                        Flexible(
                          child: _fit(
                            lit,
                            Text(
                              label,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelLarge!
                                  .copyWith(
                                    color: colors.ink,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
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
      ),
    );
  }
}

/// The outlined pill beside the silver one: [label] in plain text on a
/// hairline. A null [onTap] dims it.
class LinkedOutlineButton extends StatelessWidget {
  const LinkedOutlineButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.glass = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  /// The review screen's look (#129): a faint glass fill, a glass border and
  /// the label in the secondary text colour.
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final ink = glass ? colors.text2 : colors.text;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? Opacities.disabled : 1,
        child: Material(
          color: glass
              ? colors.text.withValues(alpha: PatternTokens.glassFill)
              : colors.surface,
          shape: StadiumBorder(
            side: BorderSide(color: glass ? colors.glassLine : colors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Space.minTarget),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.s16,
                    vertical: Space.s8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[
                        Icon(
                          icon,
                          size: PatternTokens.closeIconSize,
                          color: ink,
                        ),
                        const SizedBox(width: Space.s4),
                      ],
                      Flexible(
                        child: _fit(
                          glass,
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelLarge!
                                .copyWith(
                                  color: ink,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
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
    );
  }
}

/// The sticky bar under the page: a raised surface with a hairline on top and
/// the screen's bottom inset below. [ghost] (outlined) and the silver
/// [primary] sit side by side, the same height; the silver one is wider. With
/// [stackOnLargeText], large text puts the silver one over the outlined one,
/// each as wide as the bar, so neither label wraps letter by letter.
class LinkedBottomBar extends StatelessWidget {
  const LinkedBottomBar({
    super.key,
    required this.ghost,
    required this.primary,
    this.stackOnLargeText = false,
  });

  final Widget ghost;
  final Widget primary;
  final bool stackOnLargeText;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      // The surface runs on under a showing snack; only the buttons rise.
      child: FincyBottomBar(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            Space.screen,
            Space.s12,
            Space.screen,
            Space.s12 + MediaQuery.paddingOf(context).bottom,
          ),
          child:
              stackOnLargeText &&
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
      ),
    );
  }
}
