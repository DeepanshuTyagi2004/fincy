import 'pending_people.dart';
import 'splits_models.dart';
import 'splits_repository.dart';

/// Why a split cannot be saved as it stands.
enum SplitBlock {
  notAddingUp,
  pendingNeedsYouAsPayer,
  zeroShareNeedsGroup,
  nobody,
  needsAccount,

  /// A person not on Fincy is in the draft: they must join Fincy first.
  needsJoin,
}

/// What saving a split does: a [server] request (null when nothing goes to
/// the server), the device-only [local] entries, or a [block] reason.
class SplitDraft {
  const SplitDraft({this.server, this.local = const [], this.block});

  final SplitRequest? server;
  final List<PendingEntry> local;
  final SplitBlock? block;
}

const _me = 'me';

bool _isPending(String id) => id.startsWith(pendingIdPrefix);

/// Turns computed [shares] (one per id in [ids], `'me'` for the user) and the
/// payer into a server request and local entries, or a block reason.
///
/// A person not on Fincy (pending) blocks the draft (needsJoin): they must join
/// Fincy first. The local-entry path below stays for the device-only people
/// saved before this rule and is no longer reached by a new split. The server
/// request is built only when a Fincy person other than the user has a share,
/// or someone else paid. Otherwise the split is local only (`server == null`,
/// no block). When [meUserId] is null (the server's part could not be loaded)
/// and a request would be needed, the draft is blocked with needsAccount and
/// nothing is saved.
///
/// Blocks, in order: nobody, notAddingUp, needsJoin, needsAccount,
/// pendingNeedsYouAsPayer (someone
/// else paid and a pending person has a share, or the payer is pending),
/// zeroShareNeedsGroup (someone else paid, your share is 0, no group).
SplitDraft buildSplitDraft({
  required int total,
  required List<String> ids,
  required List<int>? shares,
  required String payerId,
  required String? meUserId,
  required String? groupId,
  required String? note,
  required DateTime at,
  DateTime? occurredOn,
  List<String> fileIds = const [],
}) {
  final payerIsMe = payerId == _me;
  final onlyMe = ids.every((id) => id == _me);
  final noOtherShare =
      shares != null &&
      [
        for (var i = 0; i < ids.length; i++)
          if (ids[i] != _me) shares[i],
      ].every((p) => p == 0);
  if (payerIsMe && (onlyMe || noOtherShare)) {
    return const SplitDraft(block: SplitBlock.nobody);
  }
  if (shares == null) return const SplitDraft(block: SplitBlock.notAddingUp);
  // New splits are with people on Fincy only (#177). Amounts already kept on
  // this phone for a person not on Fincy stay readable and can be settled.
  if (ids.any(_isPending) || _isPending(payerId)) {
    return const SplitDraft(block: SplitBlock.needsJoin);
  }

  var myShare = 0;
  var pendingShare = false;
  var fincyOther = false;
  final serverShares = <Share>[];
  final local = <PendingEntry>[];
  for (var i = 0; i < ids.length; i++) {
    final id = ids[i];
    final paise = shares[i];
    if (id == _me) {
      myShare += paise;
    } else if (_isPending(id)) {
      if (paise > 0) {
        pendingShare = true;
        local.add(
          PendingEntry(
            memberId: id,
            paise: paise,
            note: note == null || note.isEmpty ? null : note,
            at: at,
          ),
        );
      }
    } else if (paise > 0) {
      fincyOther = true;
    }
  }
  final needsServer = !payerIsMe || fincyOther;
  if (needsServer && meUserId == null) {
    return const SplitDraft(block: SplitBlock.needsAccount);
  }
  if (!payerIsMe && (pendingShare || _isPending(payerId))) {
    return const SplitDraft(block: SplitBlock.pendingNeedsYouAsPayer);
  }
  if (!payerIsMe && myShare == 0 && groupId == null) {
    return const SplitDraft(block: SplitBlock.zeroShareNeedsGroup);
  }
  if (!needsServer) {
    return SplitDraft(local: local);
  }
  for (var i = 0; i < ids.length; i++) {
    final id = ids[i];
    if (_isPending(id) || shares[i] == 0) continue;
    serverShares.add(
      Share(userId: id == _me ? meUserId! : id, paise: shares[i]),
    );
  }
  return SplitDraft(
    server: SplitRequest(
      groupId: groupId,
      paise: serverShares.fold(0, (a, s) => a + s.paise),
      note: note,
      payerUserId: payerIsMe ? meUserId! : payerId,
      shares: serverShares,
      occurredOn: occurredOn,
      fileIds: fileIds,
    ),
    local: local,
  );
}
