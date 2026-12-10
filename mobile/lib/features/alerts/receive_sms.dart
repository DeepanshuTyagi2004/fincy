import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/import_controller.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/states.dart';
import 'alerts_providers.dart';

/// Set once the disclosure for the SMS receiver permission has been shown, so
/// the app asks at most once from the app-open check.
const receiveSmsAskedKey = 'receive_sms_asked';

/// The RECEIVE_SMS permission for the payment alerts: it wakes the background
/// read, so an install that already has READ_SMS must be asked for it too
/// (`GOOGLE_PLAY_COMPLIANCE.md` §2.3).
class ReceiveSmsPrompt {
  ReceiveSmsPrompt(this._ref);

  final Ref _ref;

  /// Android with READ_SMS granted and RECEIVE_SMS not: the case the
  /// disclosure covers.
  Future<bool> needed() async {
    if (_ref.read(platformProvider) != TargetPlatform.android) return false;
    if (_ref.read(smsPermissionGrantedProvider) != true) return false;
    return !await _ref.read(hostApiProvider).receiveSmsGranted();
  }

  /// At app open: the disclosure is due once, for a Ready user whose alerts
  /// are on and who was never asked.
  Future<bool> dueAtOpen() async {
    if (_ref.read(authStateProvider) is! Ready) return false;
    if (!await _ref.read(paymentAlertsEnabledProvider.notifier).enabled()) {
      return false;
    }
    if (!await needed()) return false;
    final asked = await _ref.read(keyStoreProvider).read(receiveSmsAskedKey);
    // Empty counts as never asked (a wipe empties the flag).
    return asked == null || asked.isEmpty;
  }

  Future<void> markAsked() =>
      _ref.read(keyStoreProvider).write(receiveSmsAskedKey, utf8.encode('yes'));

  /// Shows the disclosure, then asks the system on Continue. Marks the
  /// question as asked either way, so Not now is not repeated at every open.
  Future<void> discloseAndRequest(BuildContext context) async {
    final host = _ref.read(hostApiProvider);
    await markAsked();
    if (!context.mounted) return;
    if (await confirmReceiveSmsDisclosure(context)) {
      await host.requestReceiveSms();
    }
  }
}

final receiveSmsPromptProvider = Provider<ReceiveSmsPrompt>(
  ReceiveSmsPrompt.new,
);

/// READ_SMS is granted but RECEIVE_SMS is not: the background read is never
/// woken by an incoming SMS, so the payment alerts do not run with the app
/// closed. Read again (invalidate) on resume and after a prompt. Null while
/// the SMS permission is not known yet. It watches that permission and is
/// dropped with its last listener, so a first answer never goes stale.
final receiveSmsMissingProvider = FutureProvider.autoDispose<bool>((ref) {
  ref.watch(smsPermissionGrantedProvider);
  return ref.read(receiveSmsPromptProvider).needed();
});

/// The disclosure before the system prompt for the SMS receiver permission.
/// True on Continue.
Future<bool> confirmReceiveSmsDisclosure(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      return Dialog(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.settingsPaymentAlertsSmsTitle, style: text.titleLarge),
              const SizedBox(height: Space.s8),
              Text(
                l10n.disclosureAlerts,
                style: text.bodyMedium!.copyWith(
                  color: context.fincyColors.text2,
                ),
              ),
              const SizedBox(height: Space.s24),
              ButtonPair(
                secondary: FincyButton(
                  label: l10n.disclosureNotNow,
                  kind: FincyButtonKind.secondary,
                  onPressed: () => Navigator.pop(context, false),
                ),
                primary: FincyButton(
                  label: l10n.settingsPaymentAlertsContinue,
                  onPressed: () => Navigator.pop(context, true),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  return ok ?? false;
}
