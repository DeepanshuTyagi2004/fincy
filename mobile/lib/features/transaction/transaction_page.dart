import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/import_controller.dart' show platformProvider;
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/chart_tap.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/pill.dart';
import '../../widgets/states.dart';
import '../../app/routes.dart';
import '../linked/linked_providers.dart';
import '../splits/more_sheet.dart';
import '../splits/new_split_page.dart';
import 'category_sheet.dart';
import 'entry_display.dart';
import 'original_sms.dart';
import '../shell/fincy_snack.dart';

/// One transaction, pushed above the shell. An id that is not in the ledger
/// shows a not-found state with a way home.
class TransactionPage extends ConsumerWidget {
  const TransactionPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ledger = ref.watch(ledgerProvider);
    // The More menu acts on the payment, so it shows only once there is one.
    final found = ledger.value?.where((e) => e.id == id).firstOrNull;
    // A full-screen state keeps its button at the bottom, above the home
    // indicator, like the detail's own buttons.
    Widget pinned(Widget state) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: state,
    );

    final Widget content = ledger.whenKept(
      loading: () => LoadingState(message: l10n.homeLoading),
      error: (_, _) => pinned(
        ErrorState(
          title: l10n.homeErrorTitle,
          message: l10n.homeErrorMessage,
          actionLabel: l10n.homeErrorRetry,
          onAction: () => ref.invalidate(ledgerProvider),
          pinAction: true,
        ),
      ),
      data: (entries) {
        final matches = entries.where((e) => e.id == id);
        if (matches.isEmpty) {
          return pinned(
            ErrorState(
              title: l10n.txnNotFoundTitle,
              message: l10n.txnNotFoundMessage,
              actionLabel: l10n.notFoundAction,
              onAction: () => context.go('/home'),
              pinAction: true,
            ),
          );
        }
        // A payment inside a clubbed group is reached from the group page:
        // show it as it reads on its own, not as the group's net (#105).
        var shown = matches.first;
        if (shown.groupStatus == GroupStatus.clubbed) {
          final own = ref
              .watch(linkedGroupProvider(shown.groupId!))
              .value
              ?.members
              .where((m) => m.id == id)
              .firstOrNull;
          if (own != null) shown = ownEntry(own);
        }
        return _Detail(
          entry: shown,
          all: entries,
          now: ref.watch(nowProvider),
          pattern: ref
              .watch(patternsProvider)
              .value
              ?.where((p) => p.id == matches.first.patternId)
              .firstOrNull,
          onChangeCategory: () => _changeCategory(context, ref, matches.first),
          onLooksRight: () => _looksRight(context, ref, matches.first),
          onNotPayment: (excluded) =>
              _setExcluded(context, ref, matches.first, excluded),
        );
      },
    );

    return FincyScaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.screen,
              vertical: Space.s8,
            ),
            child: Row(
              children: [
                FincyCard(
                  radius: Radii.pill,
                  child: SizedBox.square(
                    dimension: Space.minTarget,
                    child: BackButton(
                      onPressed: () =>
                          // A deep link opens this as the only route: back goes
                          // home.
                          context.canPop()
                          ? context.pop()
                          : context.go('/home'),
                    ),
                  ),
                ),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.transactionTitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                if (found != null)
                  FincyCard(
                    radius: Radii.pill,
                    child: SizedBox.square(
                      dimension: Space.minTarget,
                      child: IconButton(
                        key: const ValueKey('txn-more'),
                        tooltip: l10n.splitsMoreLabel,
                        icon: const Icon(Icons.more_horiz_rounded),
                        onPressed: () => _more(context, ref, found),
                      ),
                    ),
                  )
                else
                  // Keeps the title centred.
                  const SizedBox.square(dimension: Space.minTarget),
              ],
            ),
          ),
          Expanded(child: content),
        ],
      ),
    );
  }
}

extension on TransactionPage {
  Future<void> _more(
    BuildContext context,
    WidgetRef ref,
    LedgerEntry found,
  ) async {
    final action = await showMoreSheet(
      context,
      transfer: found.isTransfer,
      unsure: found.showsUnsure,
      looksRightLabel: found.isHeldGuess
          ? _heldConfirmLabel(AppLocalizations.of(context), found)
          : null,
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case MoreAction.changeCategory:
        await _changeCategory(context, ref, found);
      case MoreAction.split:
        _startSplit(context, found);
      case MoreAction.markTransfer:
        await _save(
          context,
          () =>
              ref.read(engineProvider).setTransfer(found.id, isTransfer: true),
        );
      case MoreAction.notTransfer:
        await _save(
          context,
          () =>
              ref.read(engineProvider).setTransfer(found.id, isTransfer: false),
        );
      case MoreAction.looksRight:
        await _looksRight(context, ref, found);
    }
  }
}

String? _rulePattern(LedgerEntry entry) => entry.upiId ?? entry.payee;

/// Runs a save that the user asked for. On failure it says so and returns
/// false; the ledger stream shows the result when it works.
Future<bool> _save(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  try {
    await action();
    return true;
  } on Object {
    showFincySnack(messenger, l10n.txnSaveFailed);
    return false;
  }
}

Future<void> _setExcluded(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
  bool excluded,
) => _save(
  context,
  () => ref.read(engineProvider).setExcluded(entry.id, excluded: excluded),
);

Future<void> _looksRight(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
) => _save(context, () => ref.read(engineProvider).confirmLooksRight(entry.id));

/// A user correction (#5): the chosen category applies to this payment only,
/// or to every payment to this UPI ID (or payee) from now on. A payment with
/// neither can only change itself.
Future<void> _changeCategory(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
) async {
  final pattern = _rulePattern(entry);
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final choice = await showCategorySheet(context, entry);
  if (choice == null) return;
  final String message;
  try {
    final engine = ref.read(engineProvider);
    if (choice.always && pattern != null) {
      await engine.upsertRule(pattern, choice.category);
    } else {
      await engine.setCategory(entry.id, choice.category);
    }
    // Fixing a held guess also confirms the read, so it joins the totals.
    if (entry.isHeldGuess) await engine.confirmLooksRight(entry.id);
    final label = categoryLabel(l10n, choice.category);
    message = entry.isHeldGuess
        ? l10n.txnCategoryChangedCounted(label)
        : choice.always && pattern != null
        ? l10n.txnCategoryChanged(entry.payeeLabelText(l10n), label)
        : l10n.txnCategoryChangedOne(label);
  } on Object {
    showFincySnack(messenger, l10n.txnCategoryFailed);
    return;
  }
  showFincySnack(messenger, message);
}

/// Opens the split screen with this payment's amount and payee.
void _startSplit(BuildContext context, LedgerEntry entry) => context.push(
  Routes.splitNew,
  extra: SplitNewArgs(
    paise: entry.amount.value,
    note: entry.payeeLabelText(AppLocalizations.of(context)),
  ),
);

/// What a held guess was read as, in words.
String _heldReading(AppLocalizations l10n, LedgerEntry entry) {
  final amount = formatRupees(entry.amount, paise: true);
  final payee = entry.payeeLabelText(l10n);
  return entry.direction == Direction.credit
      ? l10n.txnHeldReceived(amount, payee)
      : l10n.txnHeldSpent(amount, payee);
}

String _heldConfirmLabel(AppLocalizations l10n, LedgerEntry entry) =>
    entry.direction == Direction.credit
    ? l10n.txnYesReceived
    : l10n.txnYesSpent;

class _Detail extends StatelessWidget {
  const _Detail({
    required this.entry,
    required this.all,
    required this.now,
    required this.pattern,
    required this.onChangeCategory,
    required this.onLooksRight,
    required this.onNotPayment,
  });

  final VoidCallback onChangeCategory;
  final VoidCallback onLooksRight;

  /// Marks the row as not a payment (true) or counts it again (false).
  final ValueChanged<bool> onNotPayment;

  final LedgerEntry entry;
  final List<LedgerEntry> all;
  final DateTime now;

  /// The pattern behind the category, when there is one.
  final PatternCandidate? pattern;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final account = entry.accountLast4 == null
        ? entry.bank
        : l10n.txnBankAccount(entry.bank, entry.accountLast4!);
    final (
      directionLabel,
      directionIcon,
      accountLabel,
    ) = switch (entry.ledgerClass) {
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

    final manual = entry.isManual;
    final category = entry.ledgerClass == LedgerClass.spend
        ? categoryLabel(l10n, entry.category)
        : null;
    final why = category == null
        ? null
        : entry.whyCategory(l10n, pattern: pattern);

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              Space.screen,
              Space.s16,
              Space.screen,
              Space.s16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Entrance(
                  index: 0,
                  child: Column(
                    children: [
                      FincyCard(
                        radius: Radii.pill,
                        child: SizedBox.square(
                          dimension: Sizes.heroTile,
                          child: Icon(
                            entry.icon,
                            size: Sizes.heroTileIcon,
                            color: colors.text,
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.s12),
                      Text(
                        entry.payeeLabelText(l10n),
                        textAlign: TextAlign.center,
                        maxLines: Sizes.payeeMaxLines,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleLarge,
                      ),
                      const SizedBox(height: Space.s4),
                      AmountText(
                        entry.amount,
                        sign: entry.sign,
                        paise: true,
                        size: AmountSize.hero,
                        alignment: Alignment.center,
                      ),
                      const SizedBox(height: Space.s12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: Space.s8,
                        runSpacing: Space.s8,
                        children: [
                          FincyPill(label: directionLabel, icon: directionIcon),
                          if (category != null)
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
                  ),
                ),
                if (entry.showsUnsure) ...[
                  const SizedBox(height: Space.s16),
                  FincyCard(
                    padding: FincyCard.inset,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(l10n.txnUnsure, style: text.titleSmall),
                        if (entry.isHeldGuess) ...[
                          const SizedBox(height: Space.s8),
                          Text(
                            _heldReading(l10n, entry),
                            key: const ValueKey('txn-held-reading'),
                            style: text.bodyMedium,
                          ),
                        ],
                        const SizedBox(height: Space.s12),
                        _ButtonPair(
                          first: FincyButton(
                            key: const ValueKey('txn-looks-right'),
                            label: entry.isHeldGuess
                                ? _heldConfirmLabel(l10n, entry)
                                : l10n.txnLooksRight,
                            onPressed: onLooksRight,
                          ),
                          second: FincyButton(
                            key: const ValueKey('txn-fix'),
                            label: l10n.txnFix,
                            kind: FincyButtonKind.secondary,
                            onPressed: onChangeCategory,
                          ),
                        ),
                        const SizedBox(height: Space.s12),
                        FincyButton(
                          key: const ValueKey('txn-not-payment'),
                          label: l10n.txnNotPayment,
                          kind: FincyButtonKind.text,
                          onPressed: () => onNotPayment(true),
                        ),
                      ],
                    ),
                  ),
                ],
                if (entry.excluded) ...[
                  const SizedBox(height: Space.s16),
                  FincyCard(
                    padding: FincyCard.inset,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(l10n.txnNotPaymentNote, style: text.titleSmall),
                        const SizedBox(height: Space.s12),
                        FincyButton(
                          key: const ValueKey('txn-not-payment-undo'),
                          label: l10n.txnNotPaymentUndo,
                          kind: FincyButtonKind.secondary,
                          onPressed: () => onNotPayment(false),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: Space.s24),
                Entrance(
                  index: 1,
                  child: FincyCard(
                    child: Column(
                      children: [
                        _DetailRow(
                          icon: Icons.schedule_rounded,
                          label: l10n.txnWhen,
                          value: l10n.txnWhenValue(
                            formatIstDate(entry.occurredAt),
                            formatIstTime(entry.occurredAt),
                          ),
                        ),
                        if (!manual)
                          _DetailRow(
                            icon: Icons.account_balance_outlined,
                            label: accountLabel,
                            value: account,
                          ),
                        if (!manual)
                          _DetailRow(
                            icon: Icons.north_east_rounded,
                            label: l10n.txnMethod,
                            value: entry.methodLabel(l10n),
                          ),
                        _DetailRow(
                          icon: Icons.chat_bubble_outline_rounded,
                          label: l10n.txnSource,
                          value: manual
                              ? l10n.txnSourceManual
                              : l10n.txnSourceValue,
                          last: true,
                        ),
                      ],
                    ),
                  ),
                ),
                if (!manual) _ViewOriginalSms(txnId: entry.id),
                if (entry.payee != null) ...[
                  const SizedBox(height: Space.s12),
                  Entrance(
                    index: 2,
                    child: _PayeeMonth(entry: entry, all: all, now: now),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            Space.screen,
            Space.s8,
            Space.screen,
            Space.s16 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ButtonPair(
                first: FincyButton(
                  label: l10n.txnChangeCategory,
                  kind: FincyButtonKind.secondary,
                  onPressed: onChangeCategory,
                ),
                second: FincyButton(
                  label: l10n.txnSplitThis,
                  onPressed: () => _startSplit(context, entry),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "View original SMS": Android only, and only for a payment that came from an
/// inbox message. Hidden while that is still being looked up.
class _ViewOriginalSms extends ConsumerWidget {
  const _ViewOriginalSms({required this.txnId});

  final int txnId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(platformProvider) != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    final source = ref.watch(sourceSmsProvider(txnId)).value;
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

/// Two buttons side by side, the first (longer label) getting the wider half;
/// stacked at large text sizes.
class _ButtonPair extends StatelessWidget {
  const _ButtonPair({required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => stackButtons(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            first,
            const SizedBox(height: Space.s12),
            second,
          ],
        )
      : Row(
          children: [
            Expanded(flex: 3, child: first),
            const SizedBox(width: Space.s12),
            Expanded(flex: 2, child: second),
          ],
        );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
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

/// Payments to the same payee in the transaction's month: count and total,
/// one dot column per day, this payment's day in teal. "Same payee" is the
/// group Top spends and the list filter use ([spendGroupKey]), so the count
/// here is the count they show.
class _PayeeMonth extends StatelessWidget {
  const _PayeeMonth({
    required this.entry,
    required this.all,
    required this.now,
  });

  final LedgerEntry entry;
  final List<LedgerEntry> all;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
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
    final title = when.year == today.year && when.month == today.month
        ? l10n.txnPayeeThisMonth(payee)
        : l10n.txnPayeeInMonth(payee, monthName(when.month, locale));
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
