import 'package:fincy_engine/fincy_engine.dart' show LedgerEntry, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/api/api_exception.dart';
import '../../app/format.dart';
import '../../app/providers.dart' show engineProvider;
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/list_row.dart';
import '../../widgets/poster_text.dart';
import '../../widgets/reveal.dart';
import '../../widgets/section_header.dart';
import '../shell/fincy_snack.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';
import 'people_repository.dart' show peopleProvider;
import 'settle_parts.dart';
import 'settle_payment_picker.dart';
import 'settlement_link.dart';
import 'split_receipt.dart' show splitDay;
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

String _money(int paise) => formatRupees(Paise(paise));

/// Who paid whom, from the user's view when the user is a party ("You paid
/// Rohan", "Rohan paid you"), else by name.
String settlementWho(
  AppLocalizations l10n,
  Settlement s,
  String Function(String userId) nameOf,
) => switch (s.paid) {
  // Debts in different groups cancelled each other out.
  _ when s.paise == 0 => l10n.settleCancelledOut,
  true => l10n.settleRowPaid(nameOf(s.toUserId)),
  false => l10n.settleRowReceived(nameOf(s.fromUserId)),
  null => l10n.settleRowFromTo(nameOf(s.fromUserId), nameOf(s.toUserId)),
};

/// One settle-up in a history: "Settled ₹820 · 12 Dec", who paid whom under
/// it, and a link glyph when this phone has a payment linked to it. A tap opens
/// the settle-up.
class SettlementRow extends ConsumerWidget {
  const SettlementRow({
    super.key,
    required this.settlement,
    required this.nameOf,
  });

  final Settlement settlement;
  final String Function(String userId) nameOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final s = settlement;
    final linked = ref.watch(settlementPaymentsProvider).containsKey(s.linkId);
    return OrbRow(
      leading: Icon(
        Icons.check_circle_outline_rounded,
        size: Sizes.tileIcon,
        color: colors.text,
      ),
      title: l10n.settleRowTitle(_money(s.paise), splitDay(s.occurredOn)),
      subtitle: settlementWho(l10n, s, nameOf),
      trailing: linked
          ? Icon(
              Icons.link_rounded,
              key: const ValueKey('settle-linked-glyph'),
              size: Sizes.pillIcon,
              color: colors.text2,
            )
          : null,
      onTap: () => showSettlementDetail(context, s, nameOf),
    );
  }
}

/// Opens the settle-up behind the payment [entry] (the line on its page). A
/// settle-up that was removed frees the payment at once; one that cannot be
/// found offers to remove the link. Never throws.
Future<void> openLinkedSettlement(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry, [
  String? settlementId,
]) async {
  final id = settlementId ?? entry.settlementId;
  if (id == null) return;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final engine = ref.read(engineProvider);
  Settlement? found;
  try {
    found = await ref.read(splitsRepositoryProvider).settlement(id);
  } on ApiException catch (e) {
    if (e.status != 404) {
      showFincySnack(messenger, l10n.settleOpenFailed);
      return;
    }
  } on Object {
    showFincySnack(messenger, l10n.settleOpenFailed);
    return;
  }
  if (found != null && found.deleted) {
    await unlinkSettlement(engine, id);
    showFincySnack(messenger, l10n.settleLinkCleared);
    return;
  }
  if (found == null) {
    if (!navigator.mounted) return;
    final remove = await confirmDestructive(
      navigator.context,
      title: l10n.settleLinkMissingTitle,
      goes: l10n.settleLinkMissingGoes,
      stays: l10n.settleLinkMissingStays,
      permanent: false,
      confirmLabel: l10n.settleRemoveLink,
      cancelLabel: l10n.cancel,
    );
    if (remove) await unlinkSettlement(engine, id);
    return;
  }
  // Waited for: a cold start has loaded neither yet, and names would be lost.
  var people = const <Member>[];
  String? me;
  try {
    people = await ref.read(peopleProvider.future);
    me = await ref.read(meIdProvider.future);
  } on Object {
    // Shown without names.
  }
  String nameOf(String userId) => userId == me
      ? l10n.splitsYou
      : people
                .where((m) => m.userId == userId)
                .map((m) => m.name)
                .firstOrNull ??
            l10n.splitsSomeone;
  if (!navigator.mounted) return;
  await showSettlementDetail(navigator.context, found, nameOf);
}

/// Opens one settle-up as a bottom sheet.
Future<void> showSettlementDetail(
  BuildContext context,
  Settlement settlement,
  String Function(String userId) nameOf,
) => showFincyBottomSheet<void>(
  context,
  builder: (_) => SettlementDetailSheet(settlement: settlement, nameOf: nameOf),
);

/// A settle-up as a receipt: who paid whom, the amount, the day, the note and,
/// on the phone that linked one, the payment behind it. A party can delete it.
class SettlementDetailSheet extends ConsumerStatefulWidget {
  const SettlementDetailSheet({
    super.key,
    required this.settlement,
    required this.nameOf,
  });

  final Settlement settlement;
  final String Function(String userId) nameOf;

  @override
  ConsumerState<SettlementDetailSheet> createState() =>
      _SettlementDetailSheetState();
}

class _SettlementDetailSheetState extends ConsumerState<SettlementDetailSheet> {
  bool _busy = false;

  /// Why the delete did not happen; null while there is nothing to say.
  String? _error;

  /// Picks the payments behind this settle-up again: a link lost on the way is
  /// repaired here. Only this phone changes.
  Future<void> _pickPayments(
    List<({LedgerEntry payment, Paise part})> linked,
  ) async {
    var s = widget.settlement;
    final engine = ref.read(engineProvider);
    // A row of a divided settle-up: the payments are behind the whole of it.
    if (s.settleUpId case final whole?) {
      try {
        s = await ref.read(splitsRepositoryProvider).settlement(whole);
      } on Object {
        if (mounted) {
          setState(
            () => _error = AppLocalizations.of(context).settleOpenFailed,
          );
        }
        return;
      }
      if (!mounted) return;
    }
    final held = {for (final p in linked) p.payment.id: p.part.value};
    final picked = await showSettlePaymentPicker(
      context,
      receiving: s.paid == false,
      personName: widget.nameOf(s.paid == false ? s.fromUserId : s.toUserId),
      target: s.paise,
      otherParts: 0,
      picked: {for (final p in linked) p.payment.id},
      held: held,
      amounts: held,
      recorded: true,
    );
    if (picked == null) return;
    if (picked.chosen.isEmpty) return unlinkSettlement(engine, s.linkId);
    final parts = trimParts(
      takePayments(
        [
          for (final p in linked)
            if (picked.kept.contains(p.payment.id))
              SettlePart(PartKind.payment, p.part.value, p.payment),
        ],
        picked.chosen,
        target: s.paise,
        held: held,
      ),
      s.paise,
    );
    await linkSettlement(
      engine,
      settlementId: s.linkId,
      parts: paymentParts(parts),
    );
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.settleDeleteTitle,
      goes: widget.settlement.settleUpId == null
          ? l10n.settleDeleteGoes
          : l10n.settleDeleteAllGoes,
      stays: l10n.settleDeleteStays,
      confirmLabel: l10n.splitsDeleteConfirm,
      cancelLabel: l10n.cancel,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await deleteSettlementLinked(
        ref.read(splitsRepositoryProvider),
        ref.read(engineProvider),
        widget.settlement,
      );
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = outOfGroupMessage(l10n, e) ?? l10n.settleDeleteFailed;
        });
      }
      return;
    }
    if (!mounted) return;
    refreshSplits(ref);
    Navigator.of(context).pop();
  }

  void _openPayment(LedgerEntry payment) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push(Routes.txn(payment.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final soft = FincyType.p.copyWith(color: colors.soft);
    final small = FincyType.s.copyWith(color: colors.soft);
    final s = widget.settlement;
    final parts =
        ref.watch(settlementPartsProvider(s.linkId)).value ??
        const <({LedgerEntry payment, Paise part})>[];
    Widget fact(String label, String value) => Container(
      constraints: const BoxConstraints(minHeight: Space.minTarget),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: Space.s12),
      child: Row(
        children: [
          Text(label, style: soft),
          const SizedBox(width: Space.s16),
          Expanded(
            child: Text(value, textAlign: TextAlign.end, style: FincyType.body),
          ),
        ],
      ),
    );
    final note = s.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          // PosterText: it never breaks at the hyphen.
          child: PosterText(l10n.settleDetailTitle, style: FincyType.say34),
        ),
        const SizedBox(height: Space.s24),
        Text(
          settlementWho(l10n, s, widget.nameOf),
          key: const ValueKey('settle-detail-who'),
          style: soft,
        ),
        const SizedBox(height: Space.s8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AmountText(Paise(s.paise), size: AmountSize.large),
        ),
        const SizedBox(height: Space.s24),
        fact(l10n.splitDateLabel, splitDay(s.occurredOn)),
        fact(l10n.settleRecordedBy, widget.nameOf(s.createdBy)),
        if (note != null && note.isNotEmpty) fact(l10n.settleNote, note),
        Reveal(
          child: parts.isEmpty
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: Space.s24),
                    SectionHeader(title: l10n.settleLinkedPayment),
                    for (final (:payment, :part) in parts)
                      ListRow(
                        key: ValueKey('settle-linked-payment-${payment.id}'),
                        leading: TxnTile(entry: payment),
                        title: payment.payeeLabelText(l10n),
                        subtitle:
                            '${formatIstDate(payment.occurredAt)} · '
                            '${l10n.settleUsed(formatRupees(part))}',
                        trailing: AmountText(payment.paidAmount),
                        chevron: true,
                        onTap: () => _openPayment(payment),
                      ),
                    const SizedBox(height: Space.s8),
                    Text(l10n.settleLinkedNote, style: small),
                  ],
                ),
        ),
        if (s.isParty && !s.deleted && s.paise > 0) ...[
          const SizedBox(height: Space.s12),
          FincyButton(
            key: const ValueKey('settle-detail-link'),
            kind: FincyButtonKind.secondary,
            label: parts.isEmpty
                ? l10n.settleLinkPayments
                : l10n.settleChangePayments,
            onPressed: _busy ? null : () => _pickPayments(parts),
          ),
        ],
        Reveal(
          child: _error == null
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: Space.s12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: FincyType.p.copyWith(color: colors.danger),
                      ),
                    ),
                  ],
                ),
        ),
        if (s.isParty && !s.deleted) ...[
          const SizedBox(height: Space.s24),
          FincyButton(
            key: const ValueKey('settle-detail-delete'),
            kind: FincyButtonKind.destructive,
            label: l10n.settleDelete,
            onPressed: _busy ? null : _delete,
          ),
        ],
      ],
    );
  }
}
