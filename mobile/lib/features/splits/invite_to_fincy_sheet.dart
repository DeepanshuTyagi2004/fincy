import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_row.dart';
import '../../widgets/morph.dart';
import '../../widgets/states.dart';
import '../profile/profile_providers.dart';
import '../shell/fincy_snack.dart';
import 'phone_number.dart';
import 'share_text.dart';
import 'splits_widgets.dart' show PersonOrb;
import 'url_opener.dart';

/// Opens the "Invite to Fincy" sheet for someone who is not on Fincy: a ready
/// message to send by SMS, WhatsApp, email or any app. The user sends it
/// themselves; Fincy sends nothing (`GOOGLE_PLAY_COMPLIANCE.md` 3.3).
Future<void> showInviteToFincy(
  BuildContext context, {
  required String name,
  required String phone,
  String? id,
}) {
  return showFincyBottomSheet<void>(
    context,
    title: AppLocalizations.of(context).inviteToFincyTitle,
    builder: (_) => InviteToFincySheet(name: name, phone: phone, id: id),
  );
}

/// How the invite goes out. [copy] keeps it on the clipboard.
enum InviteChannel { sms, whatsApp, email, copy }

class InviteToFincySheet extends ConsumerWidget {
  const InviteToFincySheet({
    super.key,
    required this.name,
    required this.phone,
    this.id,
  });

  final String name;

  /// The saved member's id, which colours their orb everywhere else.
  final String? id;

  /// E.164, as saved on this phone.
  final String phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final referral = ref.watch(referralProvider);
    final profile = ref.watch(profileProvider);
    // The message is written once, so wait for both of its parts.
    if (referral.isLoading || profile.isLoading) {
      return Morph(child: LoadingState(message: l10n.splitsLoading));
    }
    final me = profile.value?.name.trim() ?? '';
    final link = fincyInviteLink(referral.value?.code);
    final text = l10n.inviteToFincyMessage(
      name,
      me.isEmpty ? l10n.inviteSenderFallback : me,
      link,
    );
    return Morph(
      child: _InviteBody(
        name: name,
        phone: phone,
        id: id,
        message: text,
        link: link,
      ),
    );
  }
}

class _InviteBody extends ConsumerStatefulWidget {
  const _InviteBody({
    required this.name,
    required this.phone,
    required this.message,
    required this.link,
    this.id,
  });

  final String name;
  final String? id;
  final String phone;
  final String message;
  final String link;

  @override
  ConsumerState<_InviteBody> createState() => _InviteBodyState();
}

class _InviteBodyState extends ConsumerState<_InviteBody> {
  late final TextEditingController _message = TextEditingController(
    text: widget.message,
  );

  /// WhatsApp leads the list when it can open, else SMS does.
  bool _whatsAppFirst = false;

  // Phones saved before numbers were normalised may be "98765 43210".
  late final String _e164 = normalizeIndianPhone(widget.phone) ?? widget.phone;

  @override
  void initState() {
    super.initState();
    _preferWhatsApp();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  String get _whatsApp =>
      'https://wa.me/${_e164.replaceAll(RegExp(r'\D'), '')}';

  Future<void> _preferWhatsApp() async {
    var available = false;
    try {
      available = await ref.read(urlSupportProvider)(Uri.parse(_whatsApp));
    } on Object {
      available = false;
    }
    if (available && mounted) setState(() => _whatsAppFirst = true);
  }

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).inviteOpenFailed;
    try {
      await ref.read(inviteSharerProvider)(_message.text);
    } on Object {
      showFincySnack(messenger, failed);
    }
  }

  /// Opens [uri] in the app that handles it; the share sheet when none does.
  Future<void> _open(Uri uri, {required bool check}) async {
    var opened = false;
    try {
      final canOpen = !check || await ref.read(urlSupportProvider)(uri);
      opened = canOpen && await ref.read(urlOpenerProvider)(uri);
    } on Object {
      opened = false;
    }
    if (!opened && mounted) await _share();
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = AppLocalizations.of(context).inviteMessageCopied;
    await Clipboard.setData(ClipboardData(text: _message.text));
    showFincySnack(messenger, copied);
  }

  Future<void> _send(InviteChannel channel) {
    final encoded = Uri.encodeComponent(_message.text);
    return switch (channel) {
      InviteChannel.sms => _open(
        Uri.parse(
          'sms:$_e164${ref.read(isIosProvider) ? '&' : '?'}body=$encoded',
        ),
        check: false,
      ),
      InviteChannel.whatsApp => _open(
        Uri.parse('$_whatsApp?text=$encoded'),
        check: true,
      ),
      InviteChannel.email => _open(
        Uri.parse('mailto:?body=$encoded'),
        check: false,
      ),
      InviteChannel.copy => _copy(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    Widget way(
      InviteChannel channel,
      IconData icon,
      String title,
      String subtitle,
    ) => ListRow(
      key: ValueKey('invite-channel-${channel.name}'),
      icon: icon,
      title: title,
      subtitle: subtitle,
      chevron: true,
      onTap: () => _send(channel),
    );
    final sms = way(
      InviteChannel.sms,
      Icons.sms_outlined,
      l10n.inviteViaSms,
      _e164,
    );
    final whatsApp = way(
      InviteChannel.whatsApp,
      Icons.chat_outlined,
      l10n.inviteViaWhatsApp,
      _e164,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PersonOrb(
              id: widget.id ?? _e164,
              name: widget.name,
              size: Space.s48,
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.inviteName(widget.name), style: text.titleMedium),
                  Text(
                    l10n.splitsPendingPhone(_e164),
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s16),
        TextField(
          key: const ValueKey('invite-message'),
          controller: _message,
          minLines: 3,
          maxLines: SplitsTokens.inviteMessageMaxLines,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l10n.inviteMessageLabel),
        ),
        const SizedBox(height: Space.s16),
        ...(_whatsAppFirst ? [whatsApp, sms] : [sms, whatsApp]),
        way(
          InviteChannel.email,
          Icons.mail_outline_rounded,
          l10n.inviteViaEmail,
          l10n.inviteEmailSub,
        ),
        way(
          InviteChannel.copy,
          Icons.copy_rounded,
          l10n.inviteCopyMessage,
          widget.link,
        ),
        ListRow(
          key: const ValueKey('invite-more'),
          icon: Icons.ios_share_rounded,
          title: l10n.inviteMoreWays,
          subtitle: l10n.inviteMoreSub,
          chevron: true,
          onTap: _share,
        ),
      ],
    );
  }
}
