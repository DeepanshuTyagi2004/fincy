import 'pending_people.dart';
import 'splits_models.dart';
import 'splits_repository.dart';

/// Why a split cannot be saved as it stands.
enum SplitBlock {
  notAddingUp,
  zeroShareNeedsGroup,
  nobody,

  /// Others are picked, but only the user has a share.
  noOtherShare,
  needsAccount,

  /// A person not on Fincy is in the draft: they must join Fincy first.
  needsJoin,
}

/// What saving a split does: send the [server] request, or stop at a [block]
/// reason (exactly one of the two is set).
class SplitDraft {
  const SplitDraft({this.server, this.block});

  final SplitRequest? server;
  final SplitBlock? block;
}

const _me = 'me';

bool _isPending(String id) => id.startsWith(pendingIdPrefix);

/// Turns computed [shares] (one per id in [ids], `'me'` for the user) and the
/// payer into a server request, or a block reason.
///
/// Splits are with people on Fincy only (#177): a person not on Fincy
/// (pending) blocks the draft with needsJoin. When [meUserId] is null (the
/// server's part could not be loaded) the draft is blocked with needsAccount.
///
/// Blocks, in order: nobody, noOtherShare, notAddingUp, needsJoin, needsAccount,
/// zeroShareNeedsGroup (someone else paid, your share is 0, no group).
SplitDraft buildSplitDraft({
  required int total,
  required List<String> ids,
  required List<int>? shares,
  required String payerId,
  required String? meUserId,
  required String? groupId,
  required String? note,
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
  if (payerIsMe && onlyMe) {
    return const SplitDraft(block: SplitBlock.nobody);
  }
  if (payerIsMe && noOtherShare) {
    return const SplitDraft(block: SplitBlock.noOtherShare);
  }
  if (shares == null) return const SplitDraft(block: SplitBlock.notAddingUp);
  // New splits are with people on Fincy only (#177). Amounts already kept on
  // this phone for a person not on Fincy stay readable and can be settled.
  if (ids.any(_isPending) || _isPending(payerId)) {
    return const SplitDraft(block: SplitBlock.needsJoin);
  }

  if (meUserId == null) {
    return const SplitDraft(block: SplitBlock.needsAccount);
  }
  var myShare = 0;
  final serverShares = <Share>[];
  for (var i = 0; i < ids.length; i++) {
    if (ids[i] == _me) myShare += shares[i];
    if (shares[i] == 0) continue;
    serverShares.add(
      Share(userId: ids[i] == _me ? meUserId : ids[i], paise: shares[i]),
    );
  }
  if (!payerIsMe && myShare == 0 && groupId == null) {
    return const SplitDraft(block: SplitBlock.zeroShareNeedsGroup);
  }
  return SplitDraft(
    server: SplitRequest(
      groupId: groupId,
      paise: serverShares.fold(0, (a, s) => a + s.paise),
      note: note,
      payerUserId: payerIsMe ? meUserId : payerId,
      shares: serverShares,
      occurredOn: occurredOn,
      fileIds: fileIds,
    ),
  );
}
