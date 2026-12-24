import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/clock.dart';
import '../../app/import_controller.dart' show platformProvider;
import '../../app/notification_ingest.dart';
import '../../app/providers.dart';
import '../../app/theme/home_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/confirm_dialog.dart';
import '../onboarding/notification_access_copy.dart';
import 'alerts_providers.dart';

/// Where the time of the last dismissal of the Home nudge is kept (ISO 8601,
/// UTC). Empty or unreadable means never dismissed.
const notifNudgeDismissedKey = 'notif_nudge_dismissed_at';

/// When the Home nudge was last dismissed; null when never. Loading until the
/// key store answers, so the nudge never flashes before it.
class NotifNudgeDismissed extends AsyncNotifier<DateTime?> {
  @override
  Future<DateTime?> build() async {
    // Access on forgets the dismissal, so switching it off again shows the
    // nudge at once.
    ref.listen(notificationAccessProvider, (_, on) {
      if (on == true) unawaited(_forget());
    });
    DateTime? at;
    try {
      final stored = await ref
          .read(keyStoreProvider)
          .read(notifNudgeDismissedKey);
      if (stored != null && stored.isNotEmpty) {
        at = DateTime.tryParse(utf8.decode(stored));
      }
    } on Object {
      // Unreadable counts as never dismissed.
    }
    if (at != null && ref.read(notificationAccessProvider) == true) {
      await _write(const []);
      return null;
    }
    return at;
  }

  Future<void> _forget() async {
    if (state.value == null) return;
    state = const AsyncData(null);
    await _write(const []);
  }

  /// A failed write is not an error: the dismissal then lasts only for this
  /// session.
  Future<void> _write(List<int> bytes) async {
    try {
      await ref.read(keyStoreProvider).write(notifNudgeDismissedKey, bytes);
    } on Object {
      // Nothing to tell the user.
    }
  }

  /// Hides the nudge for [NudgeTokens.snooze] from now. [nowProvider] holds
  /// its value for the life of the process, so the time is read from the live
  /// clock: a dismissal late in a long session must not count from the start.
  Future<void> dismiss() async {
    final now = ref.read(clockSourceProvider)();
    state = AsyncData(now);
    await _write(utf8.encode(now.toIso8601String()));
  }
}

final notifNudgeDismissedProvider =
    AsyncNotifierProvider<NotifNudgeDismissed, DateTime?>(
      NotifNudgeDismissed.new,
    );

/// What the "Payment alerts" switch shows: the stored flag and the system
/// notification permission.
final paymentAlertsOnProvider = Provider<bool>((ref) {
  final granted = ref.watch(osNotificationsGrantedProvider).value ?? false;
  return ref.watch(paymentAlertsEnabledProvider) && granted;
});

/// Payment alerts are on but Notification access is off, so alerts from
/// bank emails wait for the next background check (#160). Android only; null
/// access (not known yet) counts as not needed.
final notificationAccessNeededProvider = Provider<bool>(
  (ref) =>
      ref.watch(platformProvider) == TargetPlatform.android &&
      ref.watch(paymentAlertsOnProvider) &&
      ref.watch(notificationAccessProvider) == false,
);

/// The Home notice: access is needed, the user is Ready and the notice was
/// not dismissed within [NudgeTokens.snooze].
final notificationNudgeProvider = Provider<bool>((ref) {
  // Watched first, so it also sees access come on and forgets the dismissal.
  final dismissed = ref.watch(notifNudgeDismissedProvider);
  if (!ref.watch(notificationAccessNeededProvider)) return false;
  if (ref.watch(authStateProvider) is! Ready) return false;
  if (!dismissed.hasValue) return false;
  final at = dismissed.value;
  final now = ref.watch(nowProvider);
  return at == null || !now.isBefore(at.add(NudgeTokens.snooze));
});

/// Opens Android's Notification access screen. With access off the user first
/// sees the same disclosure as in onboarding (`GOOGLE_PLAY_COMPLIANCE.md`
/// §3); with it on, the screen opens at once so access can be switched off.
Future<void> openNotificationAccess(BuildContext context, WidgetRef ref) async {
  final access = ref.read(notificationAccessProvider.notifier);
  if (ref.read(notificationAccessProvider) == true ||
      await confirmNotificationAccessDisclosure(context)) {
    await access.openSettings();
  }
}

/// The disclosure before Android's Notification access screen. True on Allow.
Future<bool> confirmNotificationAccessDisclosure(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return askDialog(
    context,
    title: l10n.notifAccessTitle,
    confirmLabel: l10n.notifAccessAllow,
    cancelLabel: l10n.disclosureNotNow,
    child: const NotificationAccessCopy(),
  );
}
