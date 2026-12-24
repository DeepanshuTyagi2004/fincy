import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/frame_tokens.dart';
import '../../app/format.dart';
import '../../app/gmail/gmail_link.dart';
import '../../app/gmail/gmail_state.dart';
import '../../app/gmail/gmail_sync.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_check.dart';
import '../../widgets/list_row.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/states.dart';
import '../shell/fincy_snack.dart';
import 'profile_frame.dart';

/// The sender addresses the user added, as they change.
final userEmailSendersProvider = StreamProvider<List<String>>(
  (ref) => ref.watch(engineProvider).watchUserEmailSenders(),
);

/// Settings › Your data › Email: the linked Gmail account, its last sync,
/// Sync now, the bank sender list and Unlink.
class EmailSection extends ConsumerStatefulWidget {
  const EmailSection({super.key});

  @override
  ConsumerState<EmailSection> createState() => _EmailSectionState();
}

class _EmailSectionState extends ConsumerState<EmailSection> {
  final _sender = TextEditingController();
  bool _invalid = false;

  @override
  void dispose() {
    _sender.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    await runGuarded(context, () => ref.read(gmailLinkProvider).link());
  }

  Future<void> _add() async {
    try {
      await ref.read(engineProvider).addEmailSender(_sender.text);
    } on ArgumentError {
      setState(() => _invalid = true);
      return;
    }
    _sender.clear();
    setState(() => _invalid = false);
    unawaited(ref.read(gmailSyncProvider).rescan());
  }

  Future<void> _unlink() async {
    final l10n = AppLocalizations.of(context);
    final choice = await showFincyDialog<bool>(
      context,
      builder: (dialog) => const _UnlinkDialog(),
    );
    if (choice == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    var revoked = true;
    final ok = await runGuarded(context, () async {
      revoked = await ref
          .read(gmailLinkProvider)
          .unlink(removeEmailOnly: choice, interactive: true);
    });
    if (ok && !revoked) {
      showFincySnack(
        messenger,
        l10n.emailUnlinkUnconfirmed,
        duration: EmailSectionTokens.unconfirmedSnack,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final state = ref.watch(gmailStateProvider);
    final muted = text.bodyMedium!.copyWith(color: colors.text2);
    if (state is GmailLoading) {
      return ProfileFrame.state(
        title: l10n.settingsEmail,
        state: LoadingState(message: l10n.emailLoading),
      );
    }
    if (state is! GmailAccount) {
      return ProfileFrame(
        title: l10n.settingsEmail,
        bottom: FincyButton(label: l10n.emailLink, onPressed: _link),
        children: [
          Text(l10n.emailReads, style: muted),
          const SizedBox(height: Space.s12),
          Text(l10n.emailStays, style: muted),
          const SizedBox(height: Space.s12),
          Text(l10n.emailUnlinkNote, style: muted),
        ],
      );
    }
    final last = state.lastSync;
    final syncing = state is Syncing;
    final reconnect = state is NeedsReconnect;
    final status = switch (state) {
      Syncing(:final fetched) => l10n.emailSyncing(fetched),
      _ =>
        last == null
            ? l10n.emailNeverSynced
            : l10n.emailLastSync(formatIstDate(last)),
    };
    final senders = ref.watch(userEmailSendersProvider).value ?? const [];
    return ProfileFrame(
      title: l10n.settingsEmail,
      children: [
        CoverCard(
          pigment: Pigments.plain,
          child: Builder(
            builder: (context) {
              final ink = context.fincyColors.text;
              return Semantics(
                liveRegion: true,
                container: true,
                explicitChildNodes: true,
                child: MorphSize(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(switch (state) {
                            NeedsReconnect() => Icons.sync_problem_outlined,
                            Offline() => Icons.wifi_off_rounded,
                            Unreachable() => Icons.cloud_off_outlined,
                            _ => Icons.mail_outline,
                          }, color: ink),
                          const SizedBox(width: Space.s8),
                          Expanded(
                            child: Text(
                              l10n.gmailLinked,
                              style: FincyType.body.copyWith(color: ink),
                            ),
                          ),
                          if (syncing)
                            const SizedBox.square(
                              dimension: Space.s24,
                              child: CircularProgressIndicator(
                                strokeWidth: Sizes.spinnerStroke,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: Space.s48),
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: FrameTokens.posterMaxScale,
                        child: Text(
                          status,
                          style: FincyType.say34.copyWith(color: ink),
                        ),
                      ),
                      const SizedBox(height: Space.s8),
                      Text(
                        l10n.emailLinkedAs(state.email),
                        style: FincyType.p.copyWith(color: ink),
                      ),
                      const SizedBox(height: Space.s24),
                      if (reconnect)
                        FincyButton(
                          label: l10n.emailReconnect,
                          onPressed: _link,
                        )
                      else
                        FincyButton(
                          label: l10n.emailSyncNow,
                          icon: Icons.refresh_rounded,
                          onPressed: syncing
                              ? null
                              : () => unawaited(
                                  ref.read(gmailSyncProvider).catchUp(),
                                ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Reveal(
          child: reconnect || state is Offline || state is Unreachable
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: Space.s12),
                    Text(switch (state) {
                      NeedsReconnect() => l10n.emailReconnectNote,
                      Unreachable() => l10n.emailUnreachableNote,
                      _ => l10n.emailOfflineNote,
                    }, style: muted),
                  ],
                )
              : null,
        ),
        RowGroup(
          rows: [
            ListRow(
              title: l10n.emailFactReads,
              subtitle: l10n.emailReads,
              subtitleMaxLines: null,
              titleMaxLines: null,
            ),
            ListRow(
              title: l10n.emailFactStays,
              subtitle: l10n.emailStays,
              subtitleMaxLines: null,
              titleMaxLines: null,
            ),
          ],
        ),
        MorphSize(
          child: RowGroup(
            title: l10n.emailSendersTitle,
            rows: [
              Padding(
                padding: const EdgeInsets.only(
                  top: Space.s12,
                  bottom: Space.s8,
                ),
                child: Text(l10n.emailSendersNote, style: muted),
              ),
              if (senders.isEmpty)
                Text(
                  l10n.emailSenderNone,
                  style: text.bodySmall!.copyWith(color: colors.text3),
                ),
              for (final address in senders)
                ListRow(
                  icon: Icons.alternate_email,
                  title: address,
                  titleMaxLines: null,
                  trailing: IconButton(
                    tooltip: l10n.emailSenderRemove(address),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => unawaited(
                      ref.read(engineProvider).removeEmailSender(address),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.s12),
        TextField(
          controller: _sender,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          onSubmitted: (_) => _add(),
          decoration: InputDecoration(
            labelText: l10n.emailSenderAdd,
            errorText: _invalid ? l10n.emailSenderInvalid : null,
            suffixIcon: IconButton(
              tooltip: l10n.emailSenderAddAction,
              icon: const Icon(Icons.add_rounded),
              onPressed: _add,
            ),
          ),
        ),
        const SizedBox(height: Space.s24),
        FincyButton(
          label: l10n.emailUnlink,
          kind: FincyButtonKind.destructive,
          onPressed: _unlink,
        ),
      ],
    );
  }
}

/// The unlink confirmation: the option to remove email-only transactions and
/// the two ways out. Pops true or false (remove or keep), null to stay linked.
class _UnlinkDialog extends StatefulWidget {
  const _UnlinkDialog();

  @override
  State<_UnlinkDialog> createState() => _UnlinkDialogState();
}

class _UnlinkDialogState extends State<_UnlinkDialog> {
  bool _remove = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SilkDialog(
      title: l10n.emailUnlinkTitle,
      goes: l10n.emailUnlinkGoes,
      stays: l10n.emailUnlinkStays,
      confirmLabel: l10n.emailUnlinkConfirm,
      // Red only when it also removes transactions.
      destructive: _remove,
      onConfirm: () => Navigator.pop(context, _remove),
      secondaryLabel: l10n.emailKeepLinked,
      onSecondary: () => Navigator.pop(context),
      child: ListRow(
        title: l10n.emailUnlinkRemove,
        titleMaxLines: null,
        trailing: FincyCheck(
          value: _remove,
          onChanged: (v) => setState(() => _remove = v),
          label: l10n.emailUnlinkRemove,
        ),
        onTap: () => setState(() => _remove = !_remove),
      ),
    );
  }
}
