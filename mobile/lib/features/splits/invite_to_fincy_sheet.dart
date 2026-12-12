import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/states.dart';
import '../profile/profile_providers.dart';
import '../shell/fincy_snack.dart';
import 'invites.dart' show inviteSharerProvider;
import 'phone_number.dart';
import 'share_text.dart';
import 'url_opener.dart';

/// Opens the "Invite to Fincy" sheet for someone who is not on Fincy: a ready
/// message to send by SMS, WhatsApp or any app. The user sends it themselves;
/// Fincy sends nothing (`GOOGLE_PLAY_COMPLIANCE.md` 3.3).
Future<void> showInviteToFincy(
  BuildContext context, {
  required String name,
  required String phone,
}) {
  return showFincyBottomSheet<void>(
    context,
    title: AppLocalizations.of(context).inviteToFincyTitle,
    builder: (_) => InviteToFincySheet(name: name, phone: phone),
  );
}

class InviteToFincySheet extends ConsumerWidget {
  const InviteToFincySheet({
    super.key,
    required this.name,
    required this.phone,
  });

  final String name;

  /// E.164, as saved on this phone.
  final String phone;

  Future<void> _share(BuildContext context, WidgetRef ref, String text) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).inviteOpenFailed;
    try {
      await ref.read(inviteSharerProvider)(text);
    } on Object {
      showFincySnack(messenger, failed);
    }
  }

  /// Opens [uri] in the app that handles it; the share sheet when none does.
  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    Uri uri,
    String text, {
    required bool check,
  }) async {
    var opened = false;
    try {
      final canOpen = !check || await ref.read(urlSupportProvider)(uri);
      opened = canOpen && await ref.read(urlOpenerProvider)(uri);
    } on Object {
      opened = false;
    }
    if (!opened && context.mounted) await _share(context, ref, text);
  }

  Future<void> _copy(BuildContext context, String text) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = AppLocalizations.of(context).inviteMessageCopied;
    await Clipboard.setData(ClipboardData(text: text));
    showFincySnack(messenger, copied);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final referral = ref.watch(referralProvider);
    if (referral.isLoading) return LoadingState(message: l10n.splitsLoading);
    final me = ref.watch(profileProvider).value?.name.trim() ?? '';
    final text = l10n.inviteToFincyMessage(
      name,
      me.isEmpty ? l10n.inviteSenderFallback : me,
      fincyInviteLink(referral.value?.code),
    );
    final encoded = Uri.encodeComponent(text);
    // Phones saved before numbers were normalised may be "98765 43210".
    final e164 = normalizeIndianPhone(phone) ?? phone;
    final digits = e164.replaceAll(RegExp(r'\D'), '');
    final bodySeparator = ref.watch(isIosProvider) ? '&' : '?';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s12),
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
        ListTile(
          leading: const Icon(Icons.sms_outlined),
          title: Text(l10n.inviteViaSms),
          onTap: () => _open(
            context,
            ref,
            Uri.parse('sms:$e164${bodySeparator}body=$encoded'),
            text,
            check: false,
          ),
        ),
        ListTile(
          leading: const Icon(Icons.chat_outlined),
          title: Text(l10n.inviteViaWhatsApp),
          onTap: () => _open(
            context,
            ref,
            Uri.parse('https://wa.me/$digits?text=$encoded'),
            text,
            check: true,
          ),
        ),
        ListTile(
          leading: const Icon(Icons.ios_share),
          title: Text(l10n.inviteViaMore),
          onTap: () => _share(context, ref, text),
        ),
        ListTile(
          leading: const Icon(Icons.copy_rounded),
          title: Text(l10n.inviteCopyMessage),
          onTap: () => _copy(context, text),
        ),
      ],
    );
  }
}
