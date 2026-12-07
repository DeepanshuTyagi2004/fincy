import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/rings.dart';
import '../../widgets/states.dart';
import 'invites.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// The invite code of a group, full screen: the code in large type, when it
/// expires, Copy, Share (system share sheet) and Revoke. Opening it makes a
/// new code (`POST /v1/groups/:id/invites`); Revoke (`DELETE`) stops it
/// working and closes the screen.
class GroupInvitePage extends ConsumerStatefulWidget {
  const GroupInvitePage({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<GroupInvitePage> createState() => _GroupInvitePageState();
}

class _GroupInvitePageState extends ConsumerState<GroupInvitePage> {
  GroupInvite? _invite;
  InviteFailure? _failure;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    unawaited(_create());
  }

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final invite = await ref
          .read(splitsRepositoryProvider)
          .createInvite(widget.groupId);
      if (mounted) setState(() => _invite = invite);
    } on Object catch (e) {
      if (mounted) setState(() => _failure = inviteFailureOf(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _revoke() async {
    final invite = _invite!;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await ref
          .read(splitsRepositoryProvider)
          .revokeInvite(widget.groupId, invite.code);
      if (mounted) leave(context);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failure = inviteFailureOf(e);
        });
      }
    }
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = AppLocalizations.of(context).splitsInviteCopied;
    await Clipboard.setData(ClipboardData(text: _invite!.code));
    messenger.showSnackBar(SnackBar(content: Text(copied)));
  }

  Future<void> _share() async {
    final text = AppLocalizations.of(
      context,
    ).splitsInviteShareText(_invite!.code);
    try {
      await ref.read(inviteSharerProvider)(text);
    } on Object {
      // No share sheet on this device: Copy still works.
      await _copy();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invite = _invite;
    final failure = _failure;

    final Widget body;
    if (invite == null && failure != null) {
      body = ErrorState(
        title: l10n.splitsInviteErrorTitle,
        message: inviteFailureText(l10n, failure),
        actionLabel: l10n.splitsErrorRetry,
        onAction: _create,
      );
    } else if (invite == null) {
      body = LoadingState(message: l10n.splitsInviteLoading);
    } else {
      body = _Code(
        invite: invite,
        busy: _busy,
        error: failure == null ? null : inviteFailureText(l10n, failure),
        onCopy: _copy,
        onShare: _share,
        onRevoke: _revoke,
      );
    }
    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(title: l10n.splitsInviteTitle),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _Code extends StatelessWidget {
  const _Code({
    required this.invite,
    required this.busy,
    required this.error,
    required this.onCopy,
    required this.onShare,
    required this.onRevoke,
  });

  final GroupInvite invite;
  final bool busy;
  final String? error;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final code = invite.code;
    // Two groups of four read and dictate more easily than eight in a row.
    final half = code.length ~/ 2;
    final spaced = '${code.substring(0, half)} ${code.substring(half)}';
    return PinnedBody(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.splitsInviteBody,
            textAlign: TextAlign.center,
            style: text.bodyLarge!.copyWith(color: colors.text2),
          ),
          const SizedBox(height: Space.s16),
          Center(
            child: Rings(
              size: SplitsTokens.settleRings,
              ringCount: 2,
              center: PersonOrb(id: 'me', size: SplitsTokens.centreOrb),
            ),
          ),
          const SizedBox(height: Space.s16),
          GlassPanel(
            padding: const EdgeInsets.all(Space.s24),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  Semantics(
                    label: l10n.splitsInviteCodeLabel(code.split('').join(' ')),
                    child: ExcludeSemantics(
                      child: Text(
                        spaced,
                        textAlign: TextAlign.center,
                        style: text.displaySmall,
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    l10n.splitsInviteExpires(formatIstDate(invite.expiresAt)),
                    textAlign: TextAlign.center,
                    style: text.bodyMedium!.copyWith(color: colors.text3),
                  ),
                ],
              ),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: Space.s16),
            Semantics(
              liveRegion: true,
              child: Text(
                error!,
                textAlign: TextAlign.center,
                style: text.bodyMedium!.copyWith(color: colors.error),
              ),
            ),
          ],
        ],
      ),
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FincyButton(
            label: l10n.splitsInviteShare,
            icon: Icons.ios_share_rounded,
            onPressed: busy ? null : onShare,
          ),
          const SizedBox(height: Space.s12),
          FincyButton(
            label: l10n.splitsInviteCopy,
            icon: Icons.copy_rounded,
            kind: FincyButtonKind.secondary,
            onPressed: busy ? null : onCopy,
          ),
          FincyButton(
            label: l10n.splitsInviteRevoke,
            kind: FincyButtonKind.text,
            onPressed: busy ? null : onRevoke,
          ),
        ],
      ),
    );
  }
}
