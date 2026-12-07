import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/pill.dart';
import '../../widgets/states.dart';
import '../../app/routes.dart';
import '../splits/more_sheet.dart';
import '../splits/new_split_page.dart';
import 'category_sheet.dart';
import 'entry_display.dart';
import '../shell/fincy_snack.dart';

/// One transaction, pushed above the shell. An id that is not in the ledger
/// shows a not-found state with a way home.
class TransactionPage extends ConsumerWidget {
  const TransactionPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final ledger = ref.watch(ledgerProvider);
    // The More menu acts on the payment, so it shows only once there is one.
    final found = ledger.value?.where((e) => e.id == id).firstOrNull;
    // A full-screen state keeps its button at the bottom, above the home
    // indicator, like the detail's own buttons.
    Widget pinned(Widget state) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: state,
    );

    final Widget content = ledger.when(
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
        return _Detail(
          entry: matches.first,
          all: entries,
          now: ref.watch(nowProvider),
          onChangeCategory: _rulePattern(matches.first) == null
              ? null
              : () => _changeCategory(context, ref, matches.first),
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
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.glass,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.glassLine),
                  ),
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
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.glass,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.glassLine),
                    ),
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
      canChangeCategory: _rulePattern(found) != null,
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case MoreAction.changeCategory:
        await _changeCategory(context, ref, found);
      case MoreAction.split:
        _startSplit(context, found);
    }
  }
}

String? _rulePattern(LedgerEntry entry) => entry.upiId ?? entry.payee;

/// A user correction (#5): every payment to this UPI ID (or payee) takes the
/// chosen category from now on.
Future<void> _changeCategory(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
) async {
  final pattern = _rulePattern(entry)!;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final category = await showCategorySheet(context, entry);
  if (category == null) return;
  final String message;
  try {
    await ref.read(engineProvider).upsertRule(pattern, category);
    message = l10n.txnCategoryChanged(
      entry.payeeName(l10n),
      categoryLabel(l10n, category),
    );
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
    note: entry.payeeName(AppLocalizations.of(context)),
  ),
);

class _Detail extends StatelessWidget {
  const _Detail({
    required this.entry,
    required this.all,
    required this.now,
    required this.onChangeCategory,
  });

  final VoidCallback? onChangeCategory;

  final LedgerEntry entry;
  final List<LedgerEntry> all;
  final DateTime now;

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
      LedgerClass.needsReview => (
        l10n.txnDirectionReview,
        Icons.help_outline_rounded,
        l10n.txnAccount,
      ),
    };

    final manual = entry.isManual;
    final category = entry.ledgerClass == LedgerClass.spend
        ? categoryLabel(l10n, entry.category)
        : null;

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
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surface2,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.line),
                        ),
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
                        entry.payeeName(l10n),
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
                            FincyPill(label: category, icon: Icons.tag_rounded),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.s24),
                Entrance(
                  index: 1,
                  child: GlassPanel(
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
              _Actions(
                change: FincyButton(
                  label: l10n.txnChangeCategory,
                  kind: FincyButtonKind.secondary,
                  onPressed: onChangeCategory,
                ),
                split: FincyButton(
                  label: l10n.txnSplitThis,
                  onPressed: () => _startSplit(context, entry),
                ),
              ),
              if (onChangeCategory == null) ...[
                const SizedBox(height: Space.s8),
                Text(
                  l10n.txnNoCategoryRule,
                  textAlign: TextAlign.center,
                  style: text.bodySmall!.copyWith(color: colors.text3),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Change category and Split this side by side, the longer label getting the
/// wider half; stacked at large text sizes.
class _Actions extends StatelessWidget {
  const _Actions({required this.change, required this.split});

  final Widget change;
  final Widget split;

  @override
  Widget build(BuildContext context) => stackButtons(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            change,
            const SizedBox(height: Space.s12),
            split,
          ],
        )
      : Row(
          children: [
            Expanded(flex: 3, child: change),
            const SizedBox(width: Space.s12),
            Expanded(flex: 2, child: split),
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
            horizontal: Space.s16,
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
/// one dot column per day, this payment's day in teal.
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
    for (final e in all) {
      final at = istNow(e.occurredAt);
      if (e.payee != entry.payee ||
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

    return GlassPanel(
      padding: const EdgeInsets.all(Space.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleMedium),
          Text(summary, style: text.bodySmall!.copyWith(color: colors.text3)),
          const SizedBox(height: Space.s12),
          DotMatrix.bars(
            [
              for (final n in perDay)
                n > Sizes.payeeStripRows ? Sizes.payeeStripRows : n,
            ],
            semanticsLabel: '$title, $summary',
            rows: Sizes.payeeStripRows,
            accentIndex: when.day - 1,
          ),
        ],
      ),
    );
  }
}
