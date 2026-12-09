import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/import_controller.dart' show hostApiProvider;
import '../../app/providers.dart' show engineProvider;
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';

/// Where the SMS behind a transaction sits in the inbox (id and time only),
/// or null when no SMS event backs the payment (manual, email, notification).
final sourceSmsProvider = FutureProvider.family<SourceSmsRef?, int>(
  (ref, txnId) => ref.watch(engineProvider).sourceSmsOf(txnId),
);

/// Opens a sheet with the original message, read from the inbox now. The text
/// lives only in the sheet's state: it is never stored, cached or sent (#6).
Future<void> showOriginalSmsSheet(BuildContext context, SourceSmsRef ref) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<void>(
    context,
    title: l10n.smsSheetTitle,
    builder: (_) => _OriginalSms(source: ref),
  );
}

class _OriginalSms extends ConsumerStatefulWidget {
  const _OriginalSms({required this.source});

  final SourceSmsRef source;

  @override
  ConsumerState<_OriginalSms> createState() => _OriginalSmsState();
}

class _OriginalSmsState extends ConsumerState<_OriginalSms> {
  late final Future<({String sender, RawText body})?> _read = _load();

  Future<({String sender, RawText body})?> _load() async {
    final id = widget.source.inboxId;
    // fallback: findSmsBody(sender, receivedAt, amount) when the id is null or
    // the id lookup finds nothing (to be wired with the platform fallback).
    if (id == null) return null;
    final msg = await ref
        .read(hostApiProvider)
        .readSmsBody(id, widget.source.receivedAt.millisecondsSinceEpoch);
    final body = msg.body;
    if (!msg.found || body == null) return null;
    return (sender: msg.sender ?? '', body: RawText(body));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final note = Text(
      l10n.smsNote,
      style: text.bodySmall!.copyWith(color: colors.text3),
    );
    return FutureBuilder(
      future: _read,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator.adaptive());
        }
        final sms = snap.data;
        // A failed read looks the same as a missing message.
        if (sms == null) {
          return Text(l10n.smsGone, style: text.bodyMedium);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.smsSender,
              style: text.bodySmall!.copyWith(color: colors.text2),
            ),
            SelectableText(sms.sender, style: text.titleSmall),
            const SizedBox(height: Space.s12),
            Text(
              l10n.smsReceived,
              style: text.bodySmall!.copyWith(color: colors.text2),
            ),
            Text(
              l10n.txnWhenValue(
                formatIstDate(widget.source.receivedAt),
                formatIstTime(widget.source.receivedAt),
              ),
              style: text.titleSmall,
            ),
            const SizedBox(height: Space.s16),
            // ignore: invalid_use_of_internal_member
            SelectableText(sms.body.reveal(), style: text.bodyMedium),
            const SizedBox(height: Space.s16),
            note,
          ],
        );
      },
    );
  }
}
