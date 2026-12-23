import 'package:fincy_engine/fincy_engine.dart' show LedgerEntry, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/api/api_exception.dart';
import '../../app/format.dart';
import '../../app/providers.dart' show engineProvider;
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_card.dart';
import '../shell/fincy_snack.dart';
import '../profile/profile_providers.dart';
import '../transaction/entry_display.dart';
import 'people_repository.dart' show peopleProvider;
import 'round_action.dart';
import 'settlement_link.dart';
import 'split_receipt.dart' show splitDay;
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

String _money(int paise) => formatRupees(Paise(paise), paise: paise % 100 != 0);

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
  LedgerEntry entry,
) async {
  final id = entry.settlementId;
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
      message: l10n.settleLinkMissingMessage,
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
  /// The payer's colour: the user's own, or that person's.
  String? _hueOf(String userId) => userId == ref.watch(meIdProvider).value
      ? ref.watch(profileProvider).value?.orbHue.name
      : ref
            .watch(peopleProvider)
            .value
            ?.where((m) => m.userId == userId)
            .firstOrNull
            ?.orbHue;

  bool _busy = false;

  /// Why the delete did not happen; null while there is nothing to say.
  String? _error;

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.settleDeleteTitle,
      message: widget.settlement.settleUpId == null
          ? l10n.settleDeleteMessage
          : l10n.settleDeleteAllMessage,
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
    final text = Theme.of(context).textTheme;
    final s = widget.settlement;
    final payment = ref.watch(settlementPaymentsProvider)[s.linkId];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FincyCard(
          child: Padding(
            padding: const EdgeInsets.all(Space.s24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.settleDetailTitle,
                  style: text.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Space.s4),
                Text(
                  splitDay(s.occurredOn),
                  style: text.bodyMedium!.copyWith(color: colors.text2),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Space.s12),
                AmountText(
                  Paise(s.paise),
                  size: AmountSize.large,
                  paise: s.paise % 100 != 0,
                  alignment: Alignment.center,
                ),
                const SizedBox(height: Space.s16),
                Divider(height: 1, color: colors.surface3),
                const SizedBox(height: Space.s16),
                Row(
                  children: [
                    PersonOrb(
                      id: s.fromUserId,
                      hue: _hueOf(s.fromUserId),
                      size: Space.s24,
                    ),
                    const SizedBox(width: Space.s8),
                    Expanded(
                      child: Text(
                        settlementWho(l10n, s, widget.nameOf),
                        key: const ValueKey('settle-detail-who'),
                        style: text.bodyLarge,
                      ),
                    ),
                  ],
                ),
                if (s.note != null && s.note!.isNotEmpty) ...[
                  const SizedBox(height: Space.s12),
                  Text(
                    l10n.settleNote,
                    style: text.bodySmall!.copyWith(color: colors.text3),
                  ),
                  Text(s.note!, style: text.bodyMedium),
                ],
              ],
            ),
          ),
        ),
        if (payment != null) ...[
          const SizedBox(height: Space.s16),
          Text(
            l10n.settleLinkedPayment,
            style: text.bodySmall!.copyWith(color: colors.text2),
          ),
          const SizedBox(height: Space.s8),
          FincyCard(
            key: const ValueKey('settle-linked-payment'),
            padding: FincyCard.inset,
            onTap: () => _openPayment(payment),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(Icons.link_rounded, color: colors.accent),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.settleLinkedLine(
                          payment.payeeLabelText(l10n),
                          formatRupees(payment.paidAmount, paise: true),
                          formatIstDate(payment.occurredAt),
                        ),
                        style: text.titleSmall,
                      ),
                      Text(
                        l10n.settleUsed(
                          formatRupees(
                            payment.settledPaise ?? payment.paidAmount,
                            paise: true,
                          ),
                        ),
                        style: text.bodySmall!.copyWith(color: colors.text2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: Space.s12),
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              style: text.bodyMedium!.copyWith(color: colors.error),
            ),
          ),
        ],
        if (s.isParty && !s.deleted) ...[
          const SizedBox(height: Space.s24),
          Center(
            child: RoundAction(
              key: const ValueKey('settle-detail-delete'),
              icon: Icons.delete_outline_rounded,
              label: l10n.splitsDetailDelete,
              color: colors.error,
              onTap: _busy ? null : _delete,
            ),
          ),
        ],
      ],
    );
  }
}
