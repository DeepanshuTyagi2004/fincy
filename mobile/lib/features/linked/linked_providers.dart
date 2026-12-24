import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../shell/fincy_snack.dart';
import '../transaction/entry_display.dart';

/// The groups of payments the user has not answered yet, newest first (#105),
/// as of the last settled moment (#115).
final linkSuggestionsProvider = StreamProvider<List<LinkSuggestion>>((ref) {
  ref.watch(ledgerProvider);
  return whileSettled(ref, ref.watch(engineProvider).watchLinkSuggestions());
});

/// One group with its payments, whatever its state. Read live, with no wait
/// for a read to settle (#115): it lists the user's own payments, not totals,
/// and the page must open at once during a long read. Read again whenever the
/// ledger changes; [LinkedGroupAnswer] reads it again after an answer, as the
/// ledger does not change until the read settles.
final linkedGroupProvider = FutureProvider.family<LinkSuggestion?, int>((
  ref,
  id,
) {
  ref.watch(ledgerProvider);
  return ref.watch(engineProvider).groupDetail(id);
});

/// Payments the user can add to a clubbed group: the same person within 7
/// days (#112). Read live like [linkedGroupProvider]; read again whenever the
/// ledger changes.
final groupCandidatesProvider = FutureProvider.family<List<LedgerEntry>, int>((
  ref,
  id,
) {
  ref.watch(ledgerProvider);
  return ref.watch(engineProvider).groupCandidates(id);
});

/// How many payments each clubbed group holds, by group id.
Map<int, int> linkedCounts(Iterable<LedgerEntry> entries) {
  final counts = <int, int>{};
  for (final e in entries) {
    if (e.groupStatus == GroupStatus.clubbed) {
      counts.update(e.groupId!, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  return counts;
}

/// The entries a list shows: a clubbed group appears as its anchor only, its
/// other payments show on the group page (#105).
List<LedgerEntry> withoutClubbedMembers(Iterable<LedgerEntry> entries) => [
  for (final e in entries)
    if (!e.isClubbedMember) e,
];

/// A payment of a group as it reads on its own: its own direction and amount,
/// as spend or received, outside the group's counting.
LedgerEntry ownEntry(LedgerEntry m) => LedgerEntry(
  id: m.id,
  amount: m.amount,
  direction: m.direction,
  ledgerClass: switch (m.direction) {
    Direction.debit => LedgerClass.spend,
    Direction.credit => LedgerClass.income,
    Direction.unknown => m.ledgerClass,
  },
  occurredAt: m.occurredAt,
  bank: m.bank,
  method: m.method,
  accountLast4: m.accountLast4,
  counterparty: m.counterparty,
  note: m.note,
  upiId: m.upiId,
  category: m.category,
  subcategory: m.subcategory,
  categorySource: m.categorySource,
  merchantName: m.merchantName,
  merchantId: m.merchantId,
  merchantColor: m.merchantColor,
  patternId: m.patternId,
  transfer: m.transfer,
  transferPeer: m.transferPeer,
  unsure: m.unsure,
  looksRightConfirmed: m.looksRightConfirmed,
  excluded: m.excluded,
  channels: m.channels,
);

/// Runs one answer on a group: club, keep separate or unclub. On failure it
/// says so and returns false; the ledger stream shows the result when it works.
Future<bool> answerLink(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function(FincyEngine engine) answer,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  try {
    await answer(ref.read(engineProvider));
    return true;
  } on Object {
    showFincySnack(messenger, l10n.txnSaveFailed);
    return false;
  }
}
