import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/async_keep.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/import_controller.dart' show hostApiProvider;
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../platform/contract.g.dart' show FincyHostApi;
import '../../widgets/confirm_dialog.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/states.dart';
import '../add/entry_details_form.dart';
import '../alerts/payment_alerts.dart';
import '../linked/linked_providers.dart';
import '../splits/more_sheet.dart';
import '../splits/settlement_detail_sheet.dart' show openLinkedSettlement;
import '../splits/split_detail_sheet.dart';
import '../splits/splits_repository.dart';
import 'category_sheet.dart';
import 'entry_display.dart';
import 'payment_detail_parts.dart';
import 'same_payment_sheet.dart';
import 'swipe_to_split.dart';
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
    final found = _find(ledger.value ?? const []);
    // A full-screen state keeps its button at the bottom, above the home
    // indicator, like the detail's own buttons.
    Widget pinned(Widget state) => FincyBottomBar(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: state,
      ),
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
        final entry = _find(entries);
        if (entry == null) {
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
        var shown = entry;
        if (shown.groupStatus == GroupStatus.clubbed) {
          final own = ref
              .watch(linkedGroupProvider(shown.groupId!))
              .value
              ?.members
              .where((m) => m.id == entry.id)
              .firstOrNull;
          if (own != null) shown = ownEntry(own);
        }
        return _Detail(
          entry: shown,
          // A clubbed member is shown as its own payment, but it stays part of
          // the group: no split from it, and no payee card (the group's net is
          // what the month counts).
          canSplit: canSwipeToSplit(entry),
          splitLabel: _splitLabel(l10n, entry),
          onOpenSplit: () => startSplit(context, entry),
          clubbed: entry.groupStatus == GroupStatus.clubbed,
          onChangeCategory: () => _changeCategory(context, ref, entry),
          onLooksRight: () => _looksRight(context, ref, entry),
          onNotPayment: (excluded) =>
              _setExcluded(context, ref, entry, excluded),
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
  /// The payment this page is for. After a link the id can be a copy's: the
  /// page then shows the kept payment.
  LedgerEntry? _find(List<LedgerEntry> entries) =>
      entries.where((e) => e.id == id || e.copyIds.contains(id)).firstOrNull;

  Future<void> _more(
    BuildContext context,
    WidgetRef ref,
    LedgerEntry found,
  ) async {
    final action = await showMoreSheet(
      context,
      transfer: found.isTransfer,
      cardBill: found.transfer == TransferKind.cardBill,
      splitLabel: _splitLabel(AppLocalizations.of(context), found),
      unsure: found.showsUnsure,
      looksRightLabel: found.isHeldGuess
          ? _heldConfirmLabel(AppLocalizations.of(context), found)
          : null,
      manual: found.isManual,
      cashPart: found.cashPartOf != null,
      copies: found.copyIds.isNotEmpty,
      // A hand-added entry is deleted instead; a clubbed one leaves its group
      // first.
      canExclude:
          !found.isManual &&
          !found.excluded &&
          found.groupStatus != GroupStatus.clubbed,
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case MoreAction.changeCategory:
        await _changeCategory(context, ref, found);
      case MoreAction.split:
        startSplit(context, found);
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
      case MoreAction.notPayment:
        await _setExcluded(context, ref, found, true);
      case MoreAction.editEntry:
        await _editEntry(context, ref, found);
      case MoreAction.deleteEntry:
        await _deleteEntry(context, ref, found);
      case MoreAction.samePayment:
        await _linkSamePayment(context, ref, found);
      case MoreAction.notSamePayment:
        await _unlinkSamePayment(context, ref, found);
    }
  }
}

/// "Open split" on a split payment, "Split this" where a swipe would split,
/// else null: no split action.
String? _splitLabel(AppLocalizations l10n, LedgerEntry entry) =>
    entry.splitId != null
    ? l10n.txnOpenSplit
    : canSwipeToSplit(entry)
    ? l10n.txnSplitThis
    : null;

/// Changes the name and note of a hand-added entry. An entry with no name of
/// its own is titled by its category, as when it was added.
Future<void> _editEntry(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
) async {
  final l10n = AppLocalizations.of(context);
  final title = categoryLabel(l10n, entry.category);
  final name = entry.counterparty ?? title;
  final edited = await showFincyBottomSheet<EntryDetails>(
    context,
    title: l10n.addDetailsTitle,
    builder: (_) => EntryDetailsForm(
      details: (name: name == title ? '' : name, note: entry.note ?? ''),
    ),
  );
  if (edited == null || !context.mounted) return;
  await _save(
    context,
    () => ref
        .read(engineProvider)
        .editManualEntry(
          entry.id,
          label: edited.name.isEmpty ? title : edited.name,
          note: edited.note,
        ),
  );
}

/// Deletes a hand-added entry after a confirmation (#202). An entry with a
/// split is not deleted: a dialog sends the user to the split first.
Future<void> _deleteEntry(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final ok = await confirmDestructive(
    context,
    title: l10n.txnDeleteEntryTitle,
    message: entry.copyIds.isEmpty
        ? l10n.txnDeleteEntryMessage
        : l10n.txnDeleteEntryWithCopiesMessage,
    confirmLabel: l10n.txnDeleteEntryConfirm,
    cancelLabel: l10n.cancel,
  );
  if (!ok || !context.mounted) return;
  final DeleteEntryResult result;
  try {
    result = await ref.read(engineProvider).deleteManualEntry(entry.id);
  } on Object {
    showFincySnack(messenger, l10n.txnSaveFailed);
    return;
  }
  if (!context.mounted) return;
  switch (result) {
    case DeleteEntryResult.deleted:
      await _dropAlert(
        ref.read(hostApiProvider),
        ref.read(paymentAlertsProvider),
        entry.id,
      );
      if (!context.mounted) return;
      context.canPop() ? context.pop() : context.go('/home');
      showFincySnack(messenger, l10n.txnEntryDeleted);
    case DeleteEntryResult.notManual:
      showFincySnack(messenger, l10n.txnSaveFailed);
    case DeleteEntryResult.hasSplit:
      final open = await _askOpenSplit(context);
      if (open && context.mounted) {
        if (entry.splitId != null) {
          showSplitDetail(context, entry.splitId!);
        } else {
          await openLinkedSettlement(context, ref, entry);
        }
      }
  }
}

/// Asks which payment [entry] was read as twice and links the two, so it
/// counts once.
Future<void> _linkSamePayment(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
) async {
  final other = await showSamePaymentSheet(context, entry.id);
  if (other == null || !context.mounted) return;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final engine = ref.read(engineProvider);
  // Read now: the page may close while the link is saved.
  final host = ref.read(hostApiProvider);
  final alerts = ref.read(paymentAlertsProvider);
  final ({int keptId, int copyId})? linked;
  try {
    linked = await engine.linkSamePayment(entry.id, other);
  } on Object {
    showFincySnack(messenger, l10n.txnSaveFailed);
    return;
  }
  if (linked == null) {
    showFincySnack(messenger, l10n.samePaymentBothTied);
    return;
  }
  final copyId = linked.copyId;
  // Two quick taps both arrive before the snack is gone.
  var undone = false;
  showFincySnack(
    messenger,
    l10n.samePaymentLinked,
    actionLabel: l10n.justPaidUndo,
    // The page may be gone by the time of the tap: no context or ref here.
    onAction: () async {
      if (undone) return;
      undone = true;
      try {
        await engine.unlinkSamePayment(copyId);
      } on Object {
        showFincySnack(messenger, l10n.txnSaveFailed);
      }
    },
  );
  await _dropAlert(host, alerts, copyId);
}

/// Takes back every link to [entry], all or none.
Future<void> _unlinkSamePayment(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final engine = ref.read(engineProvider);
  final saved = await _save(context, () => engine.unlinkAllCopies(entry.id));
  if (saved) showFincySnack(messenger, l10n.samePaymentUnlinked);
}

/// The alert of a deleted row, or of a copy, would stay on the lock screen
/// pointing at a payment that is gone: cancel it (the host drops the summary
/// with its last child), then sync.
/// A failure here never undoes the delete or the link.
Future<void> _dropAlert(FincyHostApi host, PaymentAlerts alerts, int id) async {
  try {
    await host.cancelPaymentAlerts([id]);
    await alerts.sync();
  } on Object {
    // The next sync clears what it can.
  }
}

Future<bool> _askOpenSplit(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final open = await showDialog<bool>(
    context: context,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      return Dialog(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.txnDeleteSplitFirstTitle, style: text.titleLarge),
              const SizedBox(height: Space.s8),
              Text(
                l10n.txnDeleteSplitFirstMessage,
                style: text.bodyMedium!.copyWith(
                  color: context.fincyColors.text2,
                ),
              ),
              const SizedBox(height: Space.s24),
              ButtonPair(
                secondary: FincyButton(
                  label: l10n.cancel,
                  kind: FincyButtonKind.secondary,
                  onPressed: () => Navigator.pop(context, false),
                ),
                primary: FincyButton(
                  label: l10n.txnOpenSplit,
                  onPressed: () => Navigator.pop(context, true),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  return open ?? false;
}

/// What a rule for [entry] is keyed on. None for a hand-added entry: its payee
/// is only the label it was given.
String? _rulePattern(LedgerEntry entry) =>
    entry.isManual ? null : entry.upiId ?? entry.payee;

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
  final choice = await showCategorySheet(
    context,
    entry,
    guess: entry.creditGuess,
  );
  if (choice == null) return;
  final String message;
  final AnswerState before;
  final engine = ref.read(engineProvider);
  try {
    // Read before the write, so Undo puts back exactly what was there.
    before = await engine.captureAnswer(
      entry.id,
      pattern: choice.always ? pattern : null,
    );
    if (choice.always && pattern != null) {
      await engine.upsertRule(
        pattern,
        choice.category,
        correctedTxnId: entry.id,
      );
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
  showFincySnack(
    messenger,
    message,
    actionLabel: l10n.justPaidUndo,
    onAction: () => engine.restoreAnswer(before),
  );
}

/// "Your share ₹X of ₹Y · group" on a split payment, or "Counts as ₹X of ₹Y,
/// your share ₹Z" when only part of it was split; a tap opens the split.
class _YourShare extends ConsumerWidget {
  const _YourShare({required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final groupId = ref
        .watch(splitDetailProvider(entry.splitId!))
        .value
        ?.groupId;
    final group = groupId == null
        ? null
        : ref
              .watch(groupsProvider)
              .value
              ?.where((g) => g.id == groupId)
              .firstOrNull
              ?.name;
    final counted = formatRupees(entry.amount, paise: true);
    final paid = formatRupees(entry.paidAmount, paise: true);
    // A split of only part of the payment: what counts is the share plus the
    // part that was never split, so the share is named separately.
    final myShare = entry.myShare;
    final partShare = myShare == null || myShare == entry.amount
        ? null
        : formatRupees(myShare, paise: true);
    final line = partShare == null
        ? l10n.txnYourShare(counted, paid)
        : l10n.txnPartShare(counted, paid, partShare);
    return FincyCard(
      key: const ValueKey('txn-your-share'),
      padding: FincyCard.inset,
      onTap: () => showSplitDetail(context, entry.splitId!),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(Icons.call_split_rounded, color: colors.accent),
          ),
          const SizedBox(width: Space.s12),
          Expanded(
            child: Text(
              group == null ? line : l10n.txnShareWithGroup(line, group),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// On the cash part of a split share (#203): says so, and opens the payment
/// the split is on.
class _CashPart extends StatelessWidget {
  const _CashPart({required this.paymentId});

  final int paymentId;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return FincyCard(
      key: const ValueKey('txn-cash-part'),
      padding: FincyCard.inset,
      onTap: () => unawaited(context.push(Routes.txn(paymentId))),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(Icons.payments_outlined, color: colors.accent),
          ),
          const SizedBox(width: Space.s12),
          Expanded(
            child: Text(
              AppLocalizations.of(context).txnCashPart,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          ExcludeSemantics(
            child: Icon(Icons.chevron_right_rounded, color: colors.text2),
          ),
        ],
      ),
    );
  }
}

/// "Settle-up ₹820" on a payment linked to a settle-up (#187).
class _SettleUp extends ConsumerWidget {
  const _SettleUp({required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.fincyColors;
    return FincyCard(
      key: const ValueKey('txn-settle-up'),
      padding: FincyCard.inset,
      onTap: () => unawaited(openLinkedSettlement(context, ref, entry)),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(Icons.link_rounded, color: colors.accent),
          ),
          const SizedBox(width: Space.s12),
          Expanded(
            child: Text(
              AppLocalizations.of(
                context,
              ).txnSettleUp(formatRupees(entry.settledPaise!, paise: true)),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          ExcludeSemantics(
            child: Icon(Icons.chevron_right_rounded, color: colors.text2),
          ),
        ],
      ),
    );
  }
}

/// What a held guess was read as, in words.
String _heldReading(AppLocalizations l10n, LedgerEntry entry) {
  final amount = formatRupees(entry.amount, paise: true);
  final credit = entry.direction == Direction.credit;
  if (entry.payee == null) {
    return credit
        ? l10n.txnHeldReceivedNoPayee(amount)
        : l10n.txnHeldSpentNoPayee(amount);
  }
  final payee = entry.payeeLabelText(l10n);
  return credit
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
    required this.canSplit,
    required this.splitLabel,
    required this.onOpenSplit,
    required this.clubbed,
    required this.onChangeCategory,
    required this.onLooksRight,
    required this.onNotPayment,
  });

  final VoidCallback onChangeCategory;
  final VoidCallback onLooksRight;

  /// Marks the row as not a payment (true) or counts it again (false).
  final ValueChanged<bool> onNotPayment;

  final LedgerEntry entry;

  /// Whether the payment can be split by swiping it.
  final bool canSplit;

  /// The split button's words; null for no button.
  final String? splitLabel;

  /// What that button does.
  final VoidCallback onOpenSplit;

  /// Part of a clubbed group.
  final bool clubbed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    // A transfer is in no total, so a category on it would change nothing.
    final category = entry.isTransfer
        ? null
        : FincyButton(
            label: l10n.txnChangeCategory,
            kind: FincyButtonKind.secondary,
            onPressed: onChangeCategory,
          );
    final split = splitLabel == null
        ? null
        : FincyButton(
            label: splitLabel!,
            kind: FincyButtonKind.outline,
            onPressed: onOpenSplit,
          );
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final hasBar = category != null || split != null;
    return Column(
      children: [
        Expanded(
          // The whole page swipes left to split (#176, #189), not only the hero.
          child: SwipeToSplit(
            enabled: canSplit,
            onSplit: () => startSplit(context, entry),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                Space.screen,
                Space.s16,
                Space.screen,
                Space.s16 + (hasBar ? 0 : safeBottom),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Entrance(
                    index: 0,
                    child: PaymentHero(
                      entry: entry,
                      customSemanticsActions: canSplit
                          ? splitSemanticsActions(context, entry)
                          : null,
                    ),
                  ),
                  if (entry.splitId != null) ...[
                    const SizedBox(height: Space.s16),
                    _YourShare(entry: entry),
                  ],
                  if (entry.cashPartOf != null) ...[
                    const SizedBox(height: Space.s16),
                    _CashPart(paymentId: entry.cashPartOf!),
                  ],
                  if (entry.settledPaise != null) ...[
                    const SizedBox(height: Space.s16),
                    _SettleUp(entry: entry),
                  ],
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
                    child: FincyCard(child: PaymentDetailRows(entry: entry)),
                  ),
                  ViewOriginalSms(entry: entry),
                  if (entry.payee != null &&
                      !clubbed &&
                      (entry.ledgerClass == LedgerClass.spend ||
                          entry.ledgerClass == LedgerClass.income)) ...[
                    const SizedBox(height: Space.s12),
                    Entrance(index: 2, child: PayeeMonth(entry: entry)),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (hasBar)
          FincyBottomBar(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                Space.screen,
                Space.s8,
                Space.screen,
                Space.s16 + safeBottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (category != null && split != null)
                    _ButtonPair(first: category, second: split)
                  else
                    (category ?? split)!,
                ],
              ),
            ),
          ),
      ],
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
