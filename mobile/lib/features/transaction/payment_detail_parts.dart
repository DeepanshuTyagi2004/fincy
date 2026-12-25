import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/import_controller.dart' show platformProvider;
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/control_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/reveal.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/list_row.dart';
import 'entry_display.dart';
import 'income_guess.dart';
import 'original_sms.dart';

/// What a payment is, in a word, and the label of its account row.
(String, String) _classLabels(AppLocalizations l10n, LedgerEntry entry) =>
    switch (entry.ledgerClass) {
      LedgerClass.spend => (l10n.txnDirectionSpent, l10n.txnPaidFrom),
      LedgerClass.income => (l10n.txnDirectionReceived, l10n.txnReceivedIn),
      LedgerClass.transfer => (entry.transferLabel(l10n), l10n.txnAccount),
      LedgerClass.grouped => (l10n.txnTypeLinkedPlain, l10n.txnAccount),
      LedgerClass.needsReview => (
        entry.excluded ? l10n.txnNotPayment : l10n.txnDirectionReview,
        l10n.txnAccount,
      ),
    };

/// The row above a payment's facts: its category, which a tap changes, and why
/// it has it; or what the payment is when it has no category.
class PaymentCategory extends ConsumerWidget {
  const PaymentCategory({super.key, required this.entry, this.onChange});

  final LedgerEntry entry;

  /// Null draws the category as a label only.
  final VoidCallback? onChange;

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final income = entry.ledgerClass == LedgerClass.income;
    if (!income && entry.ledgerClass != LedgerClass.spend) {
      return DetailRow(
        label: l10n.txnType,
        value: _classLabels(l10n, entry).$1,
      );
    }
    final guess = income ? entry.incomeGuess : null;
    final category =
        entry.shownCategory ?? (income ? 'other_income' : entry.category);
    final why = _why(l10n, ref);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.s12,
            runSpacing: Space.s8,
            children: [
              Text(l10n.txnActCategory, style: text.titleMedium),
              Wrap(
                spacing: Space.s8,
                runSpacing: Space.s8,
                children: [
                  _CategoryChip(
                    category: guess ?? category,
                    label: guess != null
                        ? l10n.txnLooksLike(categoryLabel(l10n, guess))
                        : categoryLabel(l10n, category),
                    onTap: onChange,
                  ),
                  if (guess != null)
                    FincyChip(
                      key: const ValueKey('guess-yes'),
                      label: l10n.txnGuessYes,
                      icon: Icons.check_rounded,
                      onTap: () =>
                          confirmIncomeGuess(context, ref, entry, guess),
                    ),
                ],
              ),
            ],
          ),
          // The pattern's name may arrive after the row.
          Reveal(
            child: why == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: Space.s4),
                    child: Text(
                      why,
                      style: text.bodySmall!.copyWith(color: colors.soft),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The payment's category; a tap changes it.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.label,
    required this.onTap,
  });

  final String category;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final ink = colors.text;
    final chip = DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: colors.line),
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
                  color: colors.category(category).dye,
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
  });

  final LedgerEntry entry;
  final bool compact;

  /// False where the date already stands above.
  final bool when;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (_, accountLabel) = _classLabels(l10n, entry);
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
    return Column(
      children: [
        for (final (label, value) in rows)
          DetailRow(label: label, value: value),
      ],
    );
  }
}

/// One labelled line of a payment: what it is left, its value right.
class DetailRow extends StatelessWidget {
  const DetailRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    // At large text each takes its own line, so no word breaks.
    final stacked = stackButtons(context);
    Widget name() =>
        Text(label, style: text.bodyMedium!.copyWith(color: colors.soft));
    Widget what({TextAlign? align}) => Text(
      value,
      textAlign: align,
      style: text.titleSmall!.copyWith(color: colors.text),
    );
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s16),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [name(), what()],
                )
              : LayoutBuilder(
                  builder: (context, box) => Row(
                    children: [
                      // The label takes what it needs up to a share of the
                      // row; the value gets the rest, so a date does not wrap
                      // beside a short label.
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                        ),
                        child: name(),
                      ),
                      const SizedBox(width: Space.s12),
                      Expanded(child: what(align: TextAlign.end)),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// The bank message behind [entry]: Android only, and only for a payment that
/// came from an inbox message. Null while that is still being looked up.
SourceSmsRef? sourceSmsOf(WidgetRef ref, LedgerEntry entry) =>
    entry.isManual || ref.watch(platformProvider) != TargetPlatform.android
    ? null
    : ref.watch(sourceSmsProvider(entry.id)).value;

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
    // A hand-added payment's payee is the user's own note, not someone paid.
    if (entry.isManual ||
        entry.ledgerClass != LedgerClass.spend &&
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
      // A cash part is part of a payment already counted, not another one.
      if (e.cashPartOf == null) count++;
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
        hint: l10n.chartOpensPayments,
        child: ListRow(
          title: title,
          titleMaxLines: 2,
          subtitle: l10n.txnPayeeSummary(formatRupees(total), count),
          chevron: true,
          // The row stands for several payments, so it opens those (#236).
          onTap: () => context.push(
            Routes.transactionsFiltered(
              from: DateTime.utc(when.year, when.month),
              to: DateTime.utc(when.year, when.month + 1, 0),
              spentOnly: !income,
              receivedOnly: income,
              merchantId: entry.merchantId,
              payee: payee.trim().toLowerCase(),
            ),
          ),
        ),
      ),
    );
  }
}
