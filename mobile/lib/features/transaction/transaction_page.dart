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
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../platform/contract.g.dart' show FincyHostApi;
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_toggle.dart';
import '../../widgets/list_row.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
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
import 'original_sms.dart';
import 'payment_detail_parts.dart';
import 'payment_silk.dart';
import '../sorting/sorting_providers.dart';
import 'same_payment_sheet.dart';
import 'swipe_to_split.dart';
import 'transaction_row.dart';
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
    // A full-screen state keeps its button at the bottom, above the home
    // indicator, like the detail's own buttons.
    Widget framed(Widget state) => Builder(
      builder: (context) => Padding(
        padding: EdgeInsets.only(top: FincyContentInset.topOf(context)),
        child: Column(
          children: [
            FincyScreenHeader(title: l10n.transactionTitle),
            Expanded(child: state),
          ],
        ),
      ),
    );
    Widget pinned(Widget state) => framed(
      FincyBottomBar(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
          child: state,
        ),
      ),
    );
    // Loading, error, not found and the payment fade over each other, in one
    // scaffold: two at once would both show a snackbar.
    Widget page(String state, Widget body) => FincyScaffold(
      bleed: true,
      body: Morph(
        fill: true,
        child: KeyedSubtree(key: ValueKey(state), child: body),
      ),
    );

    return ledger.whenKept(
      loading: () =>
          page('loading', framed(LoadingState(message: l10n.homeLoading))),
      error: (_, _) => page(
        'error',
        pinned(
          ErrorState(
            title: l10n.homeErrorTitle,
            message: l10n.homeErrorMessage,
            actionLabel: l10n.homeErrorRetry,
            onAction: () => ref.invalidate(ledgerProvider),
            pinAction: true,
          ),
        ),
      ),
      data: (entries) {
        final entry = _find(entries);
        if (entry == null) {
          return page(
            'gone',
            pinned(
              ErrorState(
                title: l10n.txnNotFoundTitle,
                message: l10n.txnNotFoundMessage,
                actionLabel: l10n.notFoundAction,
                onAction: () => context.go('/home'),
                pinAction: true,
              ),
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
        return page(
          'payment',
          _Detail(
            entry: shown,
            onMore: () => _more(context, ref, entry),
            // A clubbed member is shown as its own payment, but it stays part of
            // the group: no split from it, and no payee card (the group's net is
            // what the month counts).
            canSplit: canSwipeToSplit(entry),
            splitLabel: _splitLabel(l10n, entry),
            onOpenSplit: () => startSplit(context, entry),
            clubbed: entry.groupStatus == GroupStatus.clubbed,
            onChangeCategory: () => _changeCategory(context, ref, entry),
            // One tap, like Home's Yes: every payment of a payee it can name.
            onTakeGuess: (guess) => _saveCategory(context, ref, entry, (
              category: guess,
              always: _rulePattern(entry) != null,
            )),
            onLooksRight: () => _looksRight(context, ref, entry),
            onNotPayment: (excluded) =>
                _setExcluded(context, ref, entry, excluded),
            onNote: entry.cashPartOf != null
                ? null
                : () => entry.isManual
                      ? _editEntry(context, ref, entry)
                      : _editNote(context, ref, entry),
            onSamePayment: entry.cashPartOf != null
                ? null
                : () => _linkSamePayment(context, ref, entry),
          ),
        );
      },
    );
  }
}

/// A spend nothing has put in a category: the page asks.
bool _unsorted(LedgerEntry entry) =>
    entry.ledgerClass == LedgerClass.spend &&
    entry.categorySource == CategorySource.none &&
    entry.category == defaultCategory &&
    !entry.showsUnsure &&
    !entry.isManual &&
    entry.groupStatus != GroupStatus.clubbed;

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
      entry: found,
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

/// Writes the user's note on a payment the bank named.
Future<void> _editNote(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final engine = ref.read(engineProvider);
  final edited = await showFincyBottomSheet<EntryDetails>(
    context,
    title: l10n.txnNote,
    builder: (_) => EntryDetailsForm(
      details: (name: '', note: entry.note ?? ''),
      named: false,
    ),
  );
  if (edited == null || edited.note == (entry.note ?? '')) return;
  try {
    await engine.setNote(entry.id, edited.note);
  } on Object {
    showFincySnack(messenger, l10n.txnNoteFailed);
  }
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
    goes: entry.copyIds.isEmpty
        ? l10n.txnDeleteEntryGoes
        : l10n.txnDeleteEntryWithCopiesGoes,
    stays: l10n.txnDeleteEntryStays,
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

Future<bool> _askOpenSplit(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return askDialog(
    context,
    title: l10n.txnDeleteSplitFirstTitle,
    message: l10n.txnDeleteSplitFirstMessage,
    confirmLabel: l10n.txnOpenSplit,
    cancelLabel: l10n.cancel,
  );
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
  final choice = await showCategorySheet(
    context,
    entry,
    guess:
        entry.creditGuess ??
        (_unsorted(entry)
            ? ref.read(spendGuessProvider(entry.id)).value
            : null),
    onItsPage: true,
  );
  if (choice == null || !context.mounted) return;
  await _saveCategory(context, ref, entry, choice);
}

Future<void> _saveCategory(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
  CategoryChoice choice,
) async {
  final pattern = _rulePattern(entry);
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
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
    final counted = formatRupees(entry.amount);
    final paid = formatRupees(entry.paidAmount);
    // A split of only part of the payment: what counts is the share plus the
    // part that was never split, so the share is named separately.
    final myShare = entry.myShare;
    final partShare = myShare == null || myShare == entry.amount
        ? null
        : formatRupees(myShare);
    final line = partShare == null
        ? l10n.txnYourShare(counted, paid)
        : l10n.txnPartShare(counted, paid, partShare);
    return ListRow(
      key: const ValueKey('txn-your-share'),
      icon: Icons.call_split_rounded,
      title: group == null ? line : l10n.txnShareWithGroup(line, group),
      titleMaxLines: null,
      chevron: true,
      onTap: () => showSplitDetail(context, entry.splitId!),
    );
  }
}

/// On the cash part of a split share (#203): says so, and opens the payment
/// the split is on.
class _CashPart extends StatelessWidget {
  const _CashPart({required this.paymentId});

  final int paymentId;

  @override
  Widget build(BuildContext context) => ListRow(
    key: const ValueKey('txn-cash-part'),
    icon: Icons.payments_outlined,
    title: AppLocalizations.of(context).txnCashPart,
    titleMaxLines: null,
    chevron: true,
    onTap: () => unawaited(context.push(Routes.txn(paymentId))),
  );
}

/// "Settle-up ₹820" on a payment linked to a settle-up (#187): one row for
/// each settle-up it is part of.
class _SettleUp extends ConsumerWidget {
  const _SettleUp({
    required this.entry,
    required this.settlementId,
    required this.part,
  });

  final LedgerEntry entry;
  final String settlementId;
  final Paise part;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListRow(
    key: ValueKey(
      entry.settlementLinks.values.where((p) => p.value > 0).length == 1
          ? 'txn-settle-up'
          : 'txn-settle-up-$settlementId',
    ),
    icon: Icons.link_rounded,
    title: AppLocalizations.of(context).txnSettleUp(formatRupees(part)),
    titleMaxLines: null,
    chevron: true,
    onTap: () =>
        unawaited(openLinkedSettlement(context, ref, entry, settlementId)),
  );
}

/// What a held guess was read as, in words.
String _heldReading(AppLocalizations l10n, LedgerEntry entry) {
  final amount = formatRupees(entry.amount);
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

class _Detail extends ConsumerWidget {
  const _Detail({
    required this.entry,
    required this.canSplit,
    required this.splitLabel,
    required this.onOpenSplit,
    required this.clubbed,
    required this.onMore,
    required this.onChangeCategory,
    required this.onTakeGuess,
    required this.onLooksRight,
    required this.onNotPayment,
    required this.onNote,
    required this.onSamePayment,
  });

  final VoidCallback onMore;
  final VoidCallback onChangeCategory;
  final ValueChanged<String> onTakeGuess;
  final VoidCallback onLooksRight;

  /// Null on the cash part of a split, which has no note or twin of its own.
  final VoidCallback? onNote;
  final VoidCallback? onSamePayment;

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

  /// The most round buttons in the row; More has the rest.
  static const _actions = 4;

  /// The round buttons, the first one filled: what this kind of payment most
  /// needs, then its category, message and note. A free place goes to Link.
  List<Widget> _round(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final source = sourceSmsOf(ref, entry);
    final transfer = entry.isTransfer;
    final all = [
      if (splitLabel != null)
        (
          'txn-split',
          Icons.call_split_rounded,
          l10n.swipeSplitLabel,
          splitLabel!,
          onOpenSplit,
        )
      else if (transfer && entry.transfer != null)
        (
          'txn-count-spend',
          Icons.swap_vert_rounded,
          l10n.txnActSpending,
          l10n.txnCountAsSpending,
          () => unawaited(
            _save(
              context,
              () => ref
                  .read(engineProvider)
                  .setTransfer(entry.id, isTransfer: false),
            ),
          ),
        ),
      // An unsure payment is put right on its own card below.
      if (!transfer && !entry.showsUnsure)
        (
          'txn-act-category',
          Icons.sell_outlined,
          l10n.txnActCategory,
          l10n.txnChangeCategory,
          onChangeCategory,
        ),
      if (source != null)
        (
          'txn-view-sms',
          Icons.chat_bubble_outline_rounded,
          l10n.txnActSms,
          l10n.smsViewOriginal,
          () => unawaited(showOriginalSmsSheet(context, source)),
        ),
      if (onNote != null)
        (
          'txn-add-note',
          Icons.notes_rounded,
          l10n.txnNote,
          entry.note == null ? l10n.txnAddNote : l10n.txnNote,
          onNote!,
        ),
      if (onSamePayment != null)
        (
          'txn-same',
          Icons.add_link_rounded,
          l10n.txnActLink,
          l10n.txnSamePayment,
          onSamePayment!,
        ),
    ].take(_actions);
    return [
      for (final (i, (key, icon, word, label, onTap)) in all.indexed)
        Expanded(
          child: RoundAction(
            key: ValueKey(key),
            icon: icon,
            word: word,
            label: label,
            filled: i == 0,
            onTap: onTap,
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final asks = _unsorted(entry) && !clubbed;
    final counted =
        entry.ledgerClass == LedgerClass.spend ||
        entry.ledgerClass == LedgerClass.income;
    // Held and unsure rows ask on their own card below.
    final canCount =
        !entry.isManual &&
        !clubbed &&
        !entry.showsUnsure &&
        (counted || entry.excluded);

    // The whole page swipes left to split (#176, #189), not only the silk.
    return SwipeToSplit(
      enabled: canSplit,
      onSplit: () => startSplit(context, entry),
      child: SilkPage(
        silk: PaymentSilk(
          entry: entry,
          pigment: counted && !asks && entry.shownCategory != null
              ? Pigments.of(entry.category)
              // Money that only moved is quiet: it is not spending.
              : entry.isTransfer
              ? Pigments.of(defaultCategory)
              : Pigments.brass,
          onMore: onMore,
          customSemanticsActions: canSplit
              ? splitSemanticsActions(context, entry)
              : null,
        ),
        sheet: Entrance(
          index: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Reveal(
                child: asks
                    ? _spaced(
                        _Ask(
                          entry: entry,
                          onChoose: onChangeCategory,
                          onTakeGuess: onTakeGuess,
                        ),
                      )
                    : null,
              ),
              Reveal(
                child: entry.showsUnsure ? _spaced(_unsure(l10n, text)) : null,
              ),
              Reveal(
                child: entry.excluded ? _spaced(_excluded(l10n, text)) : null,
              ),
              // Cards stand 12 from the edge, everything else 20.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.s8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _round(context, ref),
                    ),
                    const SizedBox(height: Space.s16),
                    Reveal(
                      child: asks
                          ? null
                          : PaymentCategory(
                              entry: entry,
                              onChange: onChangeCategory,
                            ),
                    ),
                    MorphSize(
                      child: PaymentDetailRows(entry: entry, when: false),
                    ),
                    Reveal(
                      child: entry.splitId != null
                          ? _YourShare(entry: entry)
                          : null,
                    ),
                    if (entry.cashPartOf != null)
                      _CashPart(paymentId: entry.cashPartOf!),
                    for (final MapEntry(:key, :value)
                        in entry.settlementLinks.entries)
                      if (value.value > 0)
                        _SettleUp(entry: entry, settlementId: key, part: value),
                    Reveal(child: canCount ? _count(l10n, text, colors) : null),
                    Reveal(
                      child: entry.isTransfer
                          ? Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: Space.s16,
                              ),
                              child: Text(
                                l10n.txnOwnMoney,
                                style: text.bodyMedium!.copyWith(
                                  color: colors.soft,
                                ),
                              ),
                            )
                          : null,
                    ),
                    Reveal(
                      child: entry.payee != null && !clubbed && counted
                          ? PayeeMonth(entry: entry)
                          : null,
                    ),
                    Reveal(
                      child: entry.ledgerClass == LedgerClass.income && !clubbed
                          ? _MonthReceived(entry: entry)
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A card above the actions, with the space under it.
  Widget _spaced(Widget card) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      card,
      const SizedBox(height: Space.s16),
    ],
  );

  Widget _count(AppLocalizations l10n, TextTheme text, FincyColors colors) =>
      DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.line)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Sizes.button),
          child: Row(
            children: [
              Expanded(
                child: ExcludeSemantics(
                  child: Text(l10n.txnCountInTotals, style: text.titleMedium),
                ),
              ),
              FincyToggle(
                key: const ValueKey('txn-count'),
                value: !entry.excluded,
                label: l10n.txnCountInTotals,
                onChanged: (on) => onNotPayment(!on),
              ),
            ],
          ),
        ),
      );

  /// A payment Fincy is not sure it read right.
  Widget _unsure(AppLocalizations l10n, TextTheme text) => FincyCard(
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
  );

  Widget _excluded(AppLocalizations l10n, TextTheme text) => FincyCard(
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
  );
}

/// What a payment with no category was: Fincy's guess to take or change, or
/// the question alone.
class _Ask extends ConsumerWidget {
  const _Ask({
    required this.entry,
    required this.onChoose,
    required this.onTakeGuess,
  });

  final LedgerEntry entry;
  final VoidCallback onChoose;
  final ValueChanged<String> onTakeGuess;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final guess = ref.watch(spendGuessProvider(entry.id)).value;
    final choose = FincyButton(
      key: const ValueKey('txn-category'),
      label: guess == null ? l10n.txnChooseCategory : l10n.justPaidChange,
      kind: guess == null ? FincyButtonKind.primary : FincyButtonKind.secondary,
      onPressed: onChoose,
    );
    return FincyCard(
      padding: const EdgeInsets.all(Space.screen),
      child: Morph(
        child: Column(
          key: ValueKey(guess == null),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              guess == null
                  ? l10n.askNoGuess
                  : l10n.justPaidCategoryQuestion(categoryLabel(l10n, guess)),
              style: FincyType.askLine.copyWith(color: colors.text),
            ),
            if (guess != null) ...[
              const SizedBox(height: Space.s4),
              Text(
                l10n.txnGuessNote,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium!.copyWith(color: colors.soft),
              ),
            ],
            const SizedBox(height: Space.s16),
            if (guess == null)
              choose
            else
              _ButtonPair(
                first: FincyButton(
                  key: const ValueKey('txn-guess'),
                  label: l10n.txnGuessYes,
                  onPressed: () => onTakeGuess(guess),
                ),
                second: choose,
              ),
          ],
        ),
      ),
    );
  }
}

/// The other money received in the same month, newest first.
class _MonthReceived extends ConsumerWidget {
  const _MonthReceived({required this.entry});

  /// Rows shown; the list behind the search has them all.
  static const _rows = 5;

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = istNow(entry.occurredAt);
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    final linked = linkedCounts(ledger);
    final all = [
      for (final e in withoutClubbedMembers(ledger))
        if (e.ledgerClass == LedgerClass.income &&
            istNow(e.occurredAt).year == month.year &&
            istNow(e.occurredAt).month == month.month)
          e,
    ];
    final others = [
      for (final e in all)
        if (e.id != entry.id) e,
    ];
    if (others.isEmpty) return const SizedBox.shrink();
    final total = all.fold(0, (sum, e) => sum + e.amount.value);
    final locale = Localizations.localeOf(context).toString();
    final now = ref.watch(nowProvider);
    return Padding(
      padding: const EdgeInsets.only(top: Space.s32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: AppLocalizations.of(
              context,
            ).txnMonthReceived(monthName(month.month, locale)),
            total: formatRupees(Paise(total)),
            // The total is of the whole month; the list holds only a few.
            actionLabel: others.length > _rows
                ? AppLocalizations.of(context).insightsViewAll
                : null,
            onAction: others.length > _rows
                ? () => context.push(
                    Routes.transactionsFiltered(
                      from: DateTime.utc(month.year, month.month),
                      to: DateTime.utc(month.year, month.month + 1, 0),
                      receivedOnly: true,
                    ),
                  )
                : null,
          ),
          for (final e in others.take(_rows))
            TransactionRow(entry: e, now: now, linkedCount: linked[e.groupId]),
        ],
      ),
    );
  }
}

/// Two buttons of equal width; stacked when large text needs the room.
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
            Expanded(child: first),
            const SizedBox(width: Space.s12),
            Expanded(child: second),
          ],
        );
}
