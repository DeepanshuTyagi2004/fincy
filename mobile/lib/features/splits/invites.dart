import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_exception.dart';
import '../../l10n/gen/app_localizations.dart';
import 'share_text.dart';
import 'splits_models.dart';
import 'splits_repository.dart';

/// Letters and digits an invite code is made of: no 0, 1, I or O, which are
/// easy to mix up. Matches the server's alphabet.
const inviteAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const inviteCodeLength = 8;

/// A code that lets someone join a group, and when it stops working.
class GroupInvite {
  const GroupInvite({required this.code, required this.expiresAt});

  factory GroupInvite.fromJson(Map<String, Object?> json) => GroupInvite(
    code: json['code']! as String,
    expiresAt: DateTime.parse(json['expiresAt']! as String),
  );

  final String code;
  final DateTime expiresAt;
}

/// Why making or using an invite failed, in words the user can act on.
enum InviteFailure { invalid, full, rateLimited, offline, failed }

InviteFailure inviteFailureOf(Object error) {
  if (error is! ApiException) return InviteFailure.failed;
  if (error.isNetwork) return InviteFailure.offline;
  return switch ((error.status, error.code)) {
    (404, 'invite_invalid') => InviteFailure.invalid,
    (409, 'group_full') => InviteFailure.full,
    (429, _) => InviteFailure.rateLimited,
    _ => InviteFailure.failed,
  };
}

String inviteFailureText(AppLocalizations l10n, InviteFailure failure) =>
    switch (failure) {
      InviteFailure.invalid => l10n.splitsJoinInvalid,
      InviteFailure.full => l10n.splitsJoinFull,
      InviteFailure.rateLimited => l10n.splitsInviteErrorRate,
      InviteFailure.offline => l10n.splitsInviteErrorOffline,
      InviteFailure.failed => l10n.splitsInviteErrorFailed,
    };

/// What the user typed, as the server wants it: upper case, only the letters
/// and digits of the alphabet, at most [inviteCodeLength] of them.
String cleanInviteCode(String input) {
  final kept = input
      .toUpperCase()
      .split('')
      .where(inviteAlphabet.contains)
      .join();
  return kept.length > inviteCodeLength
      ? kept.substring(0, inviteCodeLength)
      : kept;
}

/// Types an invite code in upper case and drops characters outside the
/// alphabet, so a paste of "k7m2 qx9p" works.
class InviteCodeFormatter extends TextInputFormatter {
  const InviteCodeFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = cleanInviteCode(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Hands text to the system share sheet; tests override it.
typedef InviteSharer = Future<void> Function(String text);

final inviteSharerProvider = Provider<InviteSharer>(
  (ref) => shareTextExternally,
);

/// Invite endpoints of the splits repository.
extension InviteRepository on SplitsRepository {
  Future<GroupInvite> createInvite(String groupId) async =>
      GroupInvite.fromJson(
        await api.post('/v1/groups/$groupId/invites') as Map<String, Object?>,
      );

  Future<void> revokeInvite(String groupId, String code) async {
    await api.delete('/v1/groups/$groupId/invites/$code');
  }

  /// Joins the group the code belongs to; already a member is fine.
  Future<GroupDetail> joinByCode(String code) async => GroupDetail.fromJson(
    await api.post('/v1/groups/join', body: {'code': code})
        as Map<String, Object?>,
  );
}
