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
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/chart_tap.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/pill.dart';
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

/// The tile, payee and hero amount; with [showPills] also the direction and
/// category pills and the line saying why that category.
class PaymentHero extends ConsumerWidget {
  const PaymentHero({
    super.key,
    required this.entry,
    this.showPills = true,
    this.customSemanticsActions,
  });

  final LedgerEntry entry;
  final bool showPills;

  /// Screen reader actions, carried by the payee's own node.
  final Map<CustomSemanticsAction, VoidCallback>? customSemanticsActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final (directionLabel, directionIcon, _) = _classLabels(l10n, entry);
    final shown = entry.shownCategory;
    final guess = entry.incomeGuess;
    final category = shown == null ? null : categoryLabel(l10n, shown);
    final pattern = showPills && category != null
        ? ref
              .watch(patternsProvider)
              .value
              ?.where((p) => p.id == entry.patternId)
              .firstOrNull
        : null;
    final why = showPills && category != null
        ? entry.whyCategory(l10n, pattern: pattern)
        : null;
    return Column(
      children: [
        // The row's own tile, scaled up, so the payment looks the same in both
        // places.
        ExcludeSemantics(
          child: SizedBox.square(
            dimension: Sizes.heroTile,
            child: FittedBox(child: TxnTile(entry: entry)),
          ),
        ),
        const SizedBox(height: Space.s12),
        Semantics(
          customSemanticsActions: customSemanticsActions,
          child: Text(
            entry.payeeLabelText(l10n),
            textAlign: TextAlign.center,
            maxLines: Sizes.payeeMaxLines,
            overflow: TextOverflow.ellipsis,
            style: text.titleLarge,
          ),
        ),
        const SizedBox(height: Space.s4),
        AmountText(
          entry.amount,
          sign: entry.sign,
          paise: true,
          size: AmountSize.hero,
          alignment: Alignment.center,
        ),
        if (showPills) ...[
          const SizedBox(height: Space.s12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              FincyPill(label: directionLabel, icon: directionIcon),
              if (guess != null) ...[
                FincyPill(
                  label: l10n.txnLooksLike(categoryLabel(l10n, guess)),
                  icon: categoryIcon(guess),
                  iconColor: categoryColor(context, guess),
                ),
                FincyPill(
                  key: const ValueKey('guess-yes'),
                  label: l10n.txnGuessYes,
                  icon: Icons.check_rounded,
                  onTap: () => confirmIncomeGuess(context, ref, entry, guess),
                ),
              ] else if (entry.txnKind == TxnKind.received && category == null)
                FincyPill(
                  label: categoryLabel(l10n, 'other_income'),
                  icon: categoryIcon('other_income'),
                  iconColor: categoryColor(context, 'other_income'),
                )
              else if (category != null)
                FincyPill(
                  label: category,
                  icon: categoryIcon(entry.category),
                  iconColor: categoryColor(context, entry.category),
                ),
            ],
          ),
          if (why != null) ...[
            const SizedBox(height: Space.s8),
            Text(
              why,
              textAlign: TextAlign.center,
              style: text.bodySmall!.copyWith(color: colors.text2),
            ),
          ],
        ],
      ],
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
  });

  final LedgerEntry entry;
  final bool compact;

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
    return Column(
      children: [
        if (note != null)
          DetailRow(
            icon: Icons.notes_rounded,
            label: l10n.txnNote,
            value: note,
          ),
        DetailRow(
          icon: Icons.schedule_rounded,
          label: l10n.txnWhen,
          value: l10n.txnWhenValue(
            formatIstDate(entry.occurredAt),
            formatIstTime(entry.occurredAt),
          ),
        ),
        if (!manual)
          DetailRow(
            icon: Icons.account_balance_outlined,
            label: accountLabel,
            value: account,
          ),
        if (!manual && !compact)
          DetailRow(
            icon: Icons.north_east_rounded,
            label: l10n.txnMethod,
            value: method,
          ),
        DetailRow(
          icon: Icons.chat_bubble_outline_rounded,
          label: l10n.txnSource,
          value: compact
              ? entry.shortSourceLabel(l10n)
              : entry.sourceLabel(l10n),
          last: true,
        ),
      ],
    );
  }
}

/// One labelled line in the payment detail card.
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.last = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: colors.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: LitTokens.padX,
            vertical: Space.s12,
          ),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: Sizes.detailRowIcon,
                    color: colors.text2,
                  ),
                ),
                const SizedBox(width: Space.s12),
                // The label takes what it needs up to a share of the row; the
                // value gets the rest, so a date does not wrap beside a short
                // label.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                  ),
                  child: Text(
                    label,
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: text.titleSmall,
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
  const ViewOriginalSms({super.key, required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (entry.isManual ||
        ref.watch(platformProvider) != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    final source = ref.watch(sourceSmsProvider(entry.id)).value;
    if (source == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.s12),
      child: FincyButton(
        key: const ValueKey('txn-view-sms'),
        label: AppLocalizations.of(context).smsViewOriginal,
        kind: FincyButtonKind.text,
        onPressed: () => showOriginalSmsSheet(context, source),
      ),
    );
  }
}

/// Payments to the same payee (or from the same payer) in the transaction's
/// month: count and total, one dot column per day, this payment's day in teal.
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
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final when = istNow(entry.occurredAt);
    final today = istNow(now);

    final perDay = List<int>.filled(
      DateTime.utc(when.year, when.month + 1, 0).day,
      0,
    );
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
      perDay[at.day - 1]++;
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
    final summary = l10n.txnPayeeSummary(formatRupees(total), count);

    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleMedium),
          Text(summary, style: text.bodySmall!.copyWith(color: colors.text3)),
          const SizedBox(height: Space.s12),
          // A tap on a day opens that day in the calendar (#106).
          ChartTap(
            label: '$title, $summary',
            hint: l10n.chartOpensCalendar,
            semanticAt: (size) =>
                ChartSlots.centre(size, when.day - 1, perDay.length),
            onTap: (p, size) => context.push(
              Routes.calendarOf(
                when.year,
                when.month,
                day: slotOf(p.dx, size.width, perDay.length) + 1,
              ),
            ),
            child: DotMatrix.bars(
              [
                for (final n in perDay)
                  n > Sizes.payeeStripRows ? Sizes.payeeStripRows : n,
              ],
              semanticsLabel: '$title, $summary',
              rows: Sizes.payeeStripRows,
              accentIndex: when.day - 1,
            ),
          ),
        ],
      ),
    );
  }
}
