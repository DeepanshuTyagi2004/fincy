import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/import_controller.dart' show platformProvider;
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/control_tokens.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/list_row.dart';
import '../../widgets/silk.dart';
import 'entry_display.dart';
import 'income_guess.dart';
import 'original_sms.dart';
import 'txn_tile.dart';

/// How a payment reads by class: the hero pill, its icon and the label of the
/// account row.
(String, IconData, String) _classLabels(
  AppLocalizations l10n,
  LedgerEntry entry,
) => switch (entry.ledgerClass) {
  LedgerClass.spend => (
    l10n.txnDirectionSpent,
    Icons.arrow_upward_rounded,
    l10n.txnPaidFrom,
  ),
  LedgerClass.income => (
    l10n.txnDirectionReceived,
    Icons.arrow_downward_rounded,
    l10n.txnReceivedIn,
  ),
  LedgerClass.transfer => (
    entry.transferLabel(l10n),
    Icons.swap_horiz_rounded,
    l10n.txnAccount,
  ),
  LedgerClass.grouped => (
    l10n.txnTypeLinkedPlain,
    Icons.link_rounded,
    l10n.txnAccount,
  ),
  LedgerClass.needsReview => (
    entry.excluded ? l10n.txnNotPayment : l10n.txnDirectionReview,
    Icons.help_outline_rounded,
    l10n.txnAccount,
  ),
};

/// The payment itself. With [showPills] (the detail page) it is the whole top
/// of the page by class: a spend is a slip on its category's silk, money
/// received and a transfer are laid open on the page. Without, only the tile,
/// payee and hero amount.
class PaymentHero extends ConsumerWidget {
  const PaymentHero({
    super.key,
    required this.entry,
    this.showPills = true,
    this.customSemanticsActions,
    this.onChangeCategory,
  });

  final LedgerEntry entry;
  final bool showPills;

  /// Screen reader actions, carried by the payee's own node.
  final Map<CustomSemanticsAction, VoidCallback>? customSemanticsActions;

  /// What the category chip does; null draws it as a label only.
  final VoidCallback? onChangeCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!showPills) return _centred(context);
    return switch (entry.ledgerClass) {
      LedgerClass.income => _received(context, ref),
      LedgerClass.transfer => _moved(context),
      _ => _slip(context, ref),
    };
  }

  Widget _payee(BuildContext context, {TextAlign? align, Color? color}) =>
      Semantics(
        customSemanticsActions: customSemanticsActions,
        child: Text(
          entry.payeeLabelText(AppLocalizations.of(context)),
          textAlign: align,
          maxLines: Sizes.payeeMaxLines,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.titleLarge!.copyWith(color: color),
        ),
      );

  Widget _amount(AlignmentGeometry alignment) => AmountText(
    entry.amount,
    sign: entry.sign,
    paise: true,
    size: AmountSize.hero,
    alignment: alignment,
  );

  Widget _centred(BuildContext context) => Column(
    children: [
      // The row's own tile, scaled up, so the payment looks the same in both
      // places.
      ExcludeSemantics(
        child: TxnTile(entry: entry, size: AppTileSize.large),
      ),
      const SizedBox(height: Space.s12),
      _payee(context, align: TextAlign.center),
      const SizedBox(height: Space.s4),
      _amount(Alignment.center),
    ],
  );

  /// Why the row has its category, when there is something to say.
  String? _why(AppLocalizations l10n, WidgetRef ref) {
    if (entry.shownCategory == null) return null;
    final pattern = ref
        .watch(patternsProvider)
        .value
        ?.where((p) => p.id == entry.patternId)
        .firstOrNull;
    return entry.whyCategory(l10n, pattern: pattern);
  }

  Widget _slip(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final (directionLabel, _, _) = _classLabels(l10n, entry);
    // Only a spend wears its category's colour.
    final spend = entry.ledgerClass == LedgerClass.spend;
    final shown = entry.shownCategory;
    final tones = spend && shown != null ? colors.category(entry.category) : null;
    final ink = tones?.onDye ?? colors.text;
    final why = _why(l10n, ref);
    final on = tones == null
        ? colors
        : colors.copyWith(
            text: ink,
            text2: ink,
            text3: ink,
            spend: ink,
            income: ink,
            line: ink.withValues(alpha: TxnTokens.onSilkLine),
          );
    final page = Theme.of(context);
    final card = Theme(
      data: page.copyWith(extensions: [on]),
      child: Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.all(Space.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  // The tile keeps the page's colours, not the slip's ink.
                  Theme(
                    data: page,
                    child: ExcludeSemantics(child: TxnTile(entry: entry)),
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: tones != null
                          ? _CategoryChip(
                              category: entry.category,
                              label: categoryLabel(l10n, shown!),
                              fill: ink,
                              ink: tones.dye,
                              onTap: onChangeCategory,
                            )
                          : Text(
                              directionLabel,
                              style: Theme.of(
                                context,
                              ).textTheme.labelLarge!.copyWith(color: ink),
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.s24),
              _payee(context, color: ink),
              const SizedBox(height: Space.s8),
              _amount(AlignmentDirectional.centerStart),
              if (why != null) ...[
                const SizedBox(height: Space.s8),
                Text(
                  why,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall!.copyWith(color: ink),
                ),
              ],
              const SizedBox(height: Space.s16),
              PaymentDetailRows(entry: entry, ruled: false),
            ],
          ),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: tones == null
          ? ColoredBox(color: colors.raised, child: card)
          : Silk(
              pigment: Pigments.of(entry.category),
              cover: true,
              child: card,
            ),
    );
  }

  Widget _received(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final shown = entry.shownCategory;
    final guess = entry.incomeGuess;
    final why = _why(l10n, ref);
    final category = shown ?? 'other_income';
    final tones = colors.category(category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ExcludeSemantics(child: TxnTile(entry: entry)),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _payee(context),
                  Text(
                    l10n.txnWhenValue(
                      formatIstDate(entry.occurredAt),
                      formatIstTime(entry.occurredAt),
                    ),
                    style: text.bodySmall!.copyWith(color: colors.soft),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s16),
        _amount(AlignmentDirectional.centerStart),
        const SizedBox(height: Space.s16),
        Wrap(
          spacing: Space.s12,
          runSpacing: Space.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _CategoryChip(
              category: guess ?? category,
              label: guess != null
                  ? l10n.txnLooksLike(categoryLabel(l10n, guess))
                  : categoryLabel(l10n, category),
              fill: tones.tint,
              ink: colors.text,
              onTap: onChangeCategory,
            ),
            if (guess != null)
              FincyChip(
                key: const ValueKey('guess-yes'),
                label: l10n.txnGuessYes,
                icon: Icons.check_rounded,
                onTap: () => confirmIncomeGuess(context, ref, entry, guess),
              )
            else
              Text(
                l10n.txnCountsAsIncome,
                style: text.bodySmall!.copyWith(color: colors.soft),
              ),
          ],
        ),
        if (why != null) ...[
          const SizedBox(height: Space.s8),
          Text(why, style: text.bodySmall!.copyWith(color: colors.soft)),
        ],
        const SizedBox(height: Space.s16),
        PaymentDetailRows(entry: entry, when: false),
      ],
    );
  }

  /// One tall path from where the money left to where it went.
  Widget _moved(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final last4 = entry.accountLast4;
    final account = last4 == null
        ? entry.bank
        : l10n.txnBankAccount(entry.bank, last4);
    final other = entry.payeeLabelText(l10n);
    final out = entry.direction != Direction.credit;
    Widget end(IconData icon, String name) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FincyAppTile.icon(icon, size: AppTileSize.large),
        const SizedBox(height: Space.s12),
        Text(name, textAlign: TextAlign.center, style: text.titleMedium),
      ],
    );
    final rail = Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s12),
      child: SizedBox(
        width: ControlTokens.underline,
        height: Space.s48,
        child: ColoredBox(color: colors.faint),
      ),
    );
    final bank = end(Icons.account_balance_outlined, account);
    final there = end(
      entry.transfer == TransferKind.cardBill
          ? Icons.credit_card_outlined
          : Icons.swap_horiz_rounded,
      other,
    );
    return Column(
      children: [
        Semantics(
          customSemanticsActions: customSemanticsActions,
          child: out ? bank : there,
        ),
        rail,
        _amount(Alignment.center),
        Text(
          l10n.txnWhenValue(
            formatIstDate(entry.occurredAt),
            formatIstTime(entry.occurredAt),
          ),
          style: text.bodySmall!.copyWith(color: colors.soft),
        ),
        rail,
        out ? there : bank,
        const SizedBox(height: Space.s12),
        Text(
          l10n.txnOwnMoney,
          textAlign: TextAlign.center,
          style: text.bodyMedium!.copyWith(color: colors.soft),
        ),
        const SizedBox(height: Space.s16),
        PaymentDetailRows(entry: entry, when: false),
      ],
    );
  }
}

/// The payment's category on the slip; a tap changes it.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.label,
    required this.fill,
    required this.ink,
    required this.onTap,
  });

  final String category;
  final String label;
  final Color fill;
  final Color ink;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chip = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.minTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s16,
            vertical: Space.s8,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(
                  categoryIcon(category),
                  size: ControlTokens.smallIcon,
                  color: ink,
                ),
              ),
              const SizedBox(width: Space.s8),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge!.copyWith(color: ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final tap = onTap;
    return Semantics(
      key: const ValueKey('txn-category'),
      container: true,
      button: tap != null,
      label: tap == null ? label : '${l10n.txnChangeCategory}, $label',
      excludeSemantics: true,
      onTap: tap,
      child: ControlTap(onTap: tap, radius: Radii.control, child: chip),
    );
  }
}

/// When, the account, Method and Source rows. [compact] folds Method into the
/// account value and shortens the source.
class PaymentDetailRows extends StatelessWidget {
  const PaymentDetailRows({
    super.key,
    required this.entry,
    this.compact = false,
    this.when = true,
    this.ruled = true,
  });

  final LedgerEntry entry;
  final bool compact;

  /// False where the date already stands above.
  final bool when;

  /// A hairline above each row; false on the slip, which has one above them.
  final bool ruled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (_, _, accountLabel) = _classLabels(l10n, entry);
    final method = entry.methodLabel(l10n);
    final last4 = entry.accountLast4;
    final account = compact
        ? (last4 == null
              ? l10n.txnBankMethod(entry.bank, method)
              : l10n.txnBankAccountMethod(entry.bank, last4, method))
        : (last4 == null ? entry.bank : l10n.txnBankAccount(entry.bank, last4));
    final manual = entry.isManual;
    final note = entry.note;
    final rows = [
      if (note != null) (l10n.txnNote, note),
      if (when)
        (
          l10n.txnWhen,
          l10n.txnWhenValue(
            formatIstDate(entry.occurredAt),
            formatIstTime(entry.occurredAt),
          ),
        ),
      if (!manual) (accountLabel, account),
      if (!manual && !compact) (l10n.txnMethod, method),
      (
        l10n.txnSource,
        compact ? entry.shortSourceLabel(l10n) : entry.sourceLabel(l10n),
      ),
    ];
    final line = BorderSide(color: context.fincyColors.line);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: ruled ? null : Border(top: line),
      ),
      child: Column(
        children: [
          for (final (label, value) in rows)
            DetailRow(label: label, value: value, ruled: ruled),
        ],
      ),
    );
  }
}

/// One labelled line of a payment: what it is left, its value right.
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.ruled = true,
  });

  final String label;
  final String value;
  final bool ruled;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: ruled ? Border(top: BorderSide(color: colors.line)) : null,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: ruled ? Space.s16 : Space.s4),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                // The label takes what it needs up to a share of the row; the
                // value gets the rest, so a date does not wrap beside a short
                // label.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                  ),
                  child: Text(
                    label,
                    style: text.bodyMedium!.copyWith(color: colors.soft),
                  ),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: text.titleSmall!.copyWith(color: colors.text),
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

/// "View original SMS": Android only, and only for a payment that came from an
/// inbox message. Hidden while that is still being looked up.
class ViewOriginalSms extends ConsumerWidget {
  const ViewOriginalSms({super.key, required this.entry, this.paired = false});

  final LedgerEntry entry;

  /// Beside another button: an outline with the short words.
  final bool paired;

  /// The message behind [entry], or null when there is none to show here.
  static SourceSmsRef? sourceOf(WidgetRef ref, LedgerEntry entry) =>
      entry.isManual || ref.watch(platformProvider) != TargetPlatform.android
      ? null
      : ref.watch(sourceSmsProvider(entry.id)).value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = sourceOf(ref, entry);
    if (source == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final button = FincyButton(
      key: const ValueKey('txn-view-sms'),
      label: paired ? l10n.txnOriginalSms : l10n.smsViewOriginal,
      icon: Icons.chat_bubble_outline_rounded,
      kind: paired ? FincyButtonKind.secondary : FincyButtonKind.text,
      onPressed: () => showOriginalSmsSheet(context, source),
    );
    return paired
        ? button
        : Padding(
            padding: const EdgeInsets.only(top: Space.s12),
            child: button,
          );
  }
}

/// Payments to the same payee (or from the same payer) in the transaction's
/// month: count and total; a tap opens that day in the calendar (#106).
/// Nothing for a payment that is neither spend nor income. "Same payee" is the
/// group Top spends and the list filter use ([spendGroupKey]), so the count
/// here is the count they show.
class PayeeMonth extends ConsumerWidget {
  const PayeeMonth({super.key, required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (entry.ledgerClass != LedgerClass.spend &&
        entry.ledgerClass != LedgerClass.income) {
      return const SizedBox.shrink();
    }
    final all = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    final now = ref.watch(nowProvider);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final when = istNow(entry.occurredAt);
    final today = istNow(now);

    var total = const Paise(0);
    var count = 0;
    final group = entry.spendKey;
    for (final e in all) {
      final at = istNow(e.occurredAt);
      if (e.spendKey != group ||
          e.ledgerClass != entry.ledgerClass ||
          at.year != when.year ||
          at.month != when.month) {
        continue;
      }
      total += e.amount;
      count++;
    }
    final payee = entry.payee!;
    final income = entry.ledgerClass == LedgerClass.income;
    final String title;
    if (when.year == today.year && when.month == today.month) {
      title = income
          ? l10n.txnPayerThisMonth(payee)
          : l10n.txnPayeeThisMonth(payee);
    } else {
      final name = monthName(when.month, locale);
      final month = when.year == today.year ? name : '$name ${when.year}';
      title = income
          ? l10n.txnPayerInMonth(payee, month)
          : l10n.txnPayeeInMonth(payee, month);
    }
    return MergeSemantics(
      child: Semantics(
        hint: l10n.chartOpensCalendar,
        child: ListRow(
          title: title,
          titleMaxLines: 2,
          subtitle: l10n.txnPayeeSummary(formatRupees(total), count),
          icon: Icons.schedule_rounded,
          chevron: true,
          onTap: () => context.push(
            Routes.calendarOf(when.year, when.month, day: when.day),
          ),
        ),
      ),
    );
  }
}
